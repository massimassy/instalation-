//+------------------------------------------------------------------+
//| GoldBasket_v1.00.mq5                                             |
//| EA grille + martingale avec hedging BUY/SELL (XAUUSD)            |
//| Chaque sens (BUY, SELL) est un panier indépendant, fermé par un  |
//| trailing stop sur le profit global du panier.                    |
//|                                                                  |
//| CHANGELOG                                                        |
//|  v1.00 : version initiale                                        |
//|   - ouverture d'un cycle BUY et/ou SELL quand le sens est vide   |
//|   - grille : nouvelle position quand le prix va de InpPasGrille  |
//|     points contre la dernière position du panier                 |
//|   - martingale : lot du niveau N = InpLot x InpMultiplicateur^N  |
//|   - trailing stop du panier (par sens) : activé dès que le       |
//|     profit atteint InpTrailDebut $, panier fermé si le profit    |
//|     recule de InpTrailDistance $ depuis son plus haut            |
//|   - profit du panier = profit + swap + commission (aller-retour) |
//|   - journal CSV des décisions (Include/DecisionLog.mqh)          |
//+------------------------------------------------------------------+
#property copyright "GoldBasket"
#property version   "1.00"
#property description "Grille + martingale BUY/SELL avec trailing stop sur le panier"

#include <Trade\Trade.mqh>
#include "..\Include\DecisionLog.mqh"

//--- Inputs
input group "=== Général ==="
input ulong  InpMagic          = 202611;  // Magic Number
input bool   InpActiverBuy     = true;    // Activer le panier BUY
input bool   InpActiverSell    = true;    // Activer le panier SELL

input group "=== Grille / martingale ==="
input double InpLot            = 0.01;    // Lot de départ
input int    InpPasGrille      = 300;     // Pas de la grille (points)
input double InpMultiplicateur = 1.5;     // Multiplicateur de lot

input group "=== Trailing stop du panier ==="
input double InpTrailDebut     = 10.0;    // Activation : profit du panier ($)
input double InpTrailDistance  = 5.0;     // Distance : recul max depuis le plus haut ($)

//--- État d'un panier (un par sens)
struct SPanier
{
   ENUM_POSITION_TYPE type;
   string             nom;
   bool               trailActif;      // trailing activé
   double             plusHaut;        // plus haut profit atteint depuis l'activation
   bool               fermetureEnCours;// fermeture lancée, à terminer si un ordre a échoué
   string             dernierRefus;    // évite de répéter le même refus dans le journal
};

//--- Photo d'un panier à un instant donné
struct SEtat
{
   int    nb;            // nombre de positions
   double profit;        // profit + swap + commission
   double lotTotal;      // somme des lots
   double dernierPrix;   // prix d'ouverture de la dernière position
   double dernierLot;    // lot de la dernière position
   long   dernierTemps;  // heure d'ouverture (ms) de la dernière position
};

CTrade       trade;
CDecisionLog journal;
SPanier      gBuy;
SPanier      gSell;

//--- Cache des commissions par position (évite de relire l'historique à chaque tick)
ulong  gComId[];
double gComValeur[];

//+------------------------------------------------------------------+
int OnInit()
{
   if(InpLot <= 0 || InpPasGrille <= 0 || InpMultiplicateur < 1.0 ||
      InpTrailDebut <= 0 || InpTrailDistance <= 0)
   {
      Print("GoldBasket : réglages invalides (lot, pas, multiplicateur >= 1, trailing > 0)");
      return(INIT_PARAMETERS_INCORRECT);
   }
   if(InpTrailDistance >= InpTrailDebut)
   {
      Print("GoldBasket : la distance du trailing doit être inférieure à son activation, sinon le panier peut fermer en perte");
      return(INIT_PARAMETERS_INCORRECT);
   }
   if(InpActiverBuy && InpActiverSell &&
      AccountInfoInteger(ACCOUNT_MARGIN_MODE) != ACCOUNT_MARGIN_MODE_RETAIL_HEDGING)
   {
      Print("GoldBasket : BUY et SELL en même temps demandent un compte en mode hedging");
      return(INIT_FAILED);
   }

   trade.SetExpertMagicNumber(InpMagic);
   trade.SetTypeFillingBySymbol(_Symbol);

   InitPanier(gBuy,  POSITION_TYPE_BUY,  "BUY");
   InitPanier(gSell, POSITION_TYPE_SELL, "SELL");

   journal.Open("GoldBasket");
   journal.Log("INIT", "DEMARRAGE", "-", InpLot, SymbolInfoDouble(_Symbol, SYMBOL_BID),
               StringFormat("Pas %d pts, multi %.2f, trailing %.2f $ / %.2f $",
                            InpPasGrille, InpMultiplicateur, InpTrailDebut, InpTrailDistance));
   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   journal.Log("INIT", "ARRET", "-", 0, SymbolInfoDouble(_Symbol, SYMBOL_BID),
               StringFormat("Raison de l'arrêt : %d", reason));
   journal.Close();
}

//+------------------------------------------------------------------+
void OnTick()
{
   GererPanier(gBuy,  InpActiverBuy);
   GererPanier(gSell, InpActiverSell);
}

//+------------------------------------------------------------------+
void InitPanier(SPanier &p, const ENUM_POSITION_TYPE type, const string nom)
{
   p.type             = type;
   p.nom              = nom;
   p.trailActif       = false;
   p.plusHaut         = 0.0;
   p.fermetureEnCours = false;
   p.dernierRefus     = "";
}

//+------------------------------------------------------------------+
//| Cycle de vie d'un panier : sortie d'abord, puis grille / entrée  |
//+------------------------------------------------------------------+
void GererPanier(SPanier &p, const bool actif)
{
   SEtat e;
   Analyser(p.type, e);

   if(e.nb == 0)
   {
      // Panier vide : on remet l'état à zéro, puis on ouvre un nouveau cycle
      p.trailActif       = false;
      p.plusHaut         = 0.0;
      p.fermetureEnCours = false;
      if(actif) OuvrirCycle(p);
      return;
   }

   // SORTIE : fermeture déjà lancée (un ordre a échoué) -> on termine
   if(p.fermetureEnCours)
   {
      FermerPanier(p, "Fin de la fermeture du panier (ordre précédent en échec)");
      return;
   }

   // SORTIE : trailing stop du panier
   string raison;
   if(TrailingDoitFermer(p, e, raison))
   {
      journal.Log("SORTIE", "FERMER", p.nom, e.lotTotal, PrixCourant(p.type), raison);
      FermerPanier(p, raison);
      return;
   }

   // SIGNAL : niveau de grille suivant (seulement si le sens est activé)
   if(actif) GererGrille(p, e);
}

//+------------------------------------------------------------------+
//| Lit les positions d'un sens (symbole + magic)                    |
//+------------------------------------------------------------------+
void Analyser(const ENUM_POSITION_TYPE type, SEtat &e)
{
   e.nb           = 0;
   e.profit       = 0.0;
   e.lotTotal     = 0.0;
   e.dernierPrix  = 0.0;
   e.dernierLot   = 0.0;
   e.dernierTemps = 0;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
      if(PositionGetInteger(POSITION_MAGIC) != (long)InpMagic) continue;
      if((ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE) != type) continue;

      double vol    = PositionGetDouble(POSITION_VOLUME);
      double prix   = PositionGetDouble(POSITION_PRICE_OPEN);
      double profit = PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP);
      long   temps  = PositionGetInteger(POSITION_TIME_MSC);
      ulong  id     = (ulong)PositionGetInteger(POSITION_IDENTIFIER);

      e.nb++;
      e.lotTotal += vol;
      e.profit   += profit + CommissionPosition(id);
      if(temps >= e.dernierTemps)
      {
         e.dernierTemps = temps;
         e.dernierPrix  = prix;
         e.dernierLot   = vol;
      }
   }
}

//+------------------------------------------------------------------+
//| Commission d'une position : commission d'entrée x 2 (la sortie   |
//| sera facturée pareil). Valeur négative, mise en cache.           |
//+------------------------------------------------------------------+
double CommissionPosition(const ulong id)
{
   int n = ArraySize(gComId);
   for(int i = 0; i < n; i++)
      if(gComId[i] == id) return(gComValeur[i]);

   if(!HistorySelectByPosition(id)) return(0.0);

   double com    = 0.0;
   bool   trouve = false;
   for(int i = HistoryDealsTotal() - 1; i >= 0; i--)
   {
      ulong deal = HistoryDealGetTicket(i);
      if(deal == 0) continue;
      if(HistoryDealGetInteger(deal, DEAL_ENTRY) != DEAL_ENTRY_IN) continue;
      com   += HistoryDealGetDouble(deal, DEAL_COMMISSION);
      trouve = true;
   }
   if(!trouve) return(0.0);   // deal pas encore dans l'historique : on réessaiera

   com *= 2.0;
   if(n >= 500) { ArrayResize(gComId, 0); ArrayResize(gComValeur, 0); n = 0; }
   ArrayResize(gComId, n + 1);
   ArrayResize(gComValeur, n + 1);
   gComId[n]     = id;
   gComValeur[n] = com;
   return(com);
}

//+------------------------------------------------------------------+
//| SORTIE : trailing stop sur le profit du panier                   |
//+------------------------------------------------------------------+
bool TrailingDoitFermer(SPanier &p, const SEtat &e, string &raison)
{
   if(!p.trailActif)
   {
      if(e.profit < InpTrailDebut) return(false);
      p.trailActif = true;
      p.plusHaut   = e.profit;
      journal.Log("SORTIE", "TRAIL_ACTIF", p.nom, e.lotTotal, PrixCourant(p.type),
                  StringFormat("Profit panier %.2f $ >= activation %.2f $ (%d positions)",
                               e.profit, InpTrailDebut, e.nb));
      return(false);
   }

   if(e.profit > p.plusHaut) p.plusHaut = e.profit;

   if(e.profit <= p.plusHaut - InpTrailDistance)
   {
      raison = StringFormat("Trailing : profit %.2f $ <= plus haut %.2f $ - %.2f $ (%d positions)",
                            e.profit, p.plusHaut, InpTrailDistance, e.nb);
      return(true);
   }
   return(false);
}

//+------------------------------------------------------------------+
//| EXECUTION : ferme toutes les positions d'un sens                 |
//+------------------------------------------------------------------+
void FermerPanier(SPanier &p, const string raison)
{
   p.fermetureEnCours = true;
   bool toutFerme = true;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
      if(PositionGetInteger(POSITION_MAGIC) != (long)InpMagic) continue;
      if((ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE) != p.type) continue;

      double vol = PositionGetDouble(POSITION_VOLUME);
      bool   ok  = trade.PositionClose(ticket);
      uint   rc  = trade.ResultRetcode();

      if(!ok || rc != TRADE_RETCODE_DONE)
      {
         toutFerme = false;
         Print("GoldBasket : échec fermeture ", p.nom, " #", ticket, " retcode ", rc,
               " (", trade.ResultRetcodeDescription(), ")");
         journal.Log("EXECUTION", "ERREUR", p.nom, vol, PrixCourant(p.type),
                     StringFormat("Fermeture refusée, retcode %u", rc), ticket);
      }
      else
      {
         journal.Log("EXECUTION", "FERME", p.nom, vol, trade.ResultPrice(), raison, ticket);
      }
   }

   if(toutFerme)
   {
      p.trailActif       = false;
      p.plusHaut         = 0.0;
      p.fermetureEnCours = false;
   }
}

//+------------------------------------------------------------------+
//| SIGNAL : panier vide -> premier niveau                           |
//+------------------------------------------------------------------+
void OuvrirCycle(SPanier &p)
{
   double lot = NormalizeLot(InpLot);
   if(p.dernierRefus == "")   // pas de répétition à chaque tick si l'ordre est refusé
      journal.Log("SIGNAL", "ENTRER", p.nom, lot, PrixCourant(p.type),
                  "Panier vide : ouverture d'un nouveau cycle (niveau 0)");
   Ouvrir(p, lot, 0);
}

//+------------------------------------------------------------------+
//| SIGNAL : prix allé de InpPasGrille points contre la dernière     |
//| position -> niveau suivant                                       |
//+------------------------------------------------------------------+
void GererGrille(SPanier &p, const SEtat &e)
{
   double prix  = PrixCourant(p.type);
   double ecart = (p.type == POSITION_TYPE_BUY) ? (e.dernierPrix - prix) : (prix - e.dernierPrix);
   if(ecart < InpPasGrille * _Point) return;

   int    niveau = e.nb;
   double lot    = LotNiveau(niveau);

   if(p.dernierRefus == "")   // pas de répétition à chaque tick si l'ordre est refusé
   {
      journal.Log("SIGNAL", "ENTRER", p.nom, lot, prix,
                  StringFormat("Prix à %.0f pts contre la dernière position (pas %d pts)",
                               ecart / _Point, InpPasGrille));
      journal.Log("LOT", "CALCUL", p.nom, lot, prix,
                  StringFormat("Niveau %d : %.2f x %.2f^%d (dernier lot ouvert %.2f)",
                               niveau, InpLot, InpMultiplicateur, niveau, e.dernierLot));
   }
   Ouvrir(p, lot, niveau);
}

//+------------------------------------------------------------------+
//| LOT : lot théorique du niveau, normalisé                         |
//| (calculé depuis le niveau et non depuis le dernier lot arrondi : |
//|  avec 0.01 x 1.5 = 0.015 -> 0.01, la martingale resterait        |
//|  bloquée à 0.01)                                                 |
//+------------------------------------------------------------------+
double LotNiveau(const int niveau)
{
   return(NormalizeLot(InpLot * MathPow(InpMultiplicateur, niveau)));
}

//+------------------------------------------------------------------+
//| FILTRE + EXECUTION : ouvre une position au marché                |
//+------------------------------------------------------------------+
bool Ouvrir(SPanier &p, const double lot, const int niveau)
{
   ENUM_ORDER_TYPE ot   = (p.type == POSITION_TYPE_BUY) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   double          prix = PrixCourant(p.type);

   // FILTRE : trading autorisé
   if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) || !MQLInfoInteger(MQL_TRADE_ALLOWED))
   {
      Refus(p, "FILTRE", "IGNORER", lot, prix, "Trading automatique désactivé dans le terminal");
      return(false);
   }

   // FILTRE : marge suffisante (sinon l'ordre serait refusé par le serveur)
   double marge = 0.0;
   if(!OrderCalcMargin(ot, _Symbol, lot, prix, marge))
   {
      Refus(p, "FILTRE", "IGNORER", lot, prix, StringFormat("Calcul de marge impossible, erreur %d", GetLastError()));
      return(false);
   }
   double libre = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
   if(marge > libre)
   {
      Refus(p, "FILTRE", "IGNORER", lot, prix, StringFormat("Marge insuffisante : %.2f $ demandés, %.2f $ libres", marge, libre));
      return(false);
   }

   // EXECUTION
   string comment = StringFormat("GoldBasket %s N%d", p.nom, niveau);
   bool   ok = (ot == ORDER_TYPE_BUY) ? trade.Buy(lot, _Symbol, 0.0, 0.0, 0.0, comment)
                                      : trade.Sell(lot, _Symbol, 0.0, 0.0, 0.0, comment);
   uint   rc = trade.ResultRetcode();

   if(!ok || rc != TRADE_RETCODE_DONE)
   {
      Refus(p, "EXECUTION", "ERREUR", lot, prix,
            StringFormat("Ouverture refusée, retcode %u (%s)", rc, trade.ResultRetcodeDescription()));
      return(false);
   }

   p.dernierRefus = "";
   journal.Log("EXECUTION", "OK", p.nom, lot, trade.ResultPrice(),
               StringFormat("Niveau %d ouvert, retcode %u", niveau, rc), trade.ResultOrder());
   return(true);
}

//+------------------------------------------------------------------+
//| JOURNAL : un refus n'est écrit qu'une fois tant qu'il se répète  |
//+------------------------------------------------------------------+
void Refus(SPanier &p, const string module, const string decision,
           const double lot, const double prix, const string raison)
{
   if(raison == p.dernierRefus) return;
   p.dernierRefus = raison;
   Print("GoldBasket : ", p.nom, " non ouvert - ", raison);
   journal.Log(module, decision, p.nom, lot, prix, raison);
}

//+------------------------------------------------------------------+
double PrixCourant(const ENUM_POSITION_TYPE type)
{
   return(type == POSITION_TYPE_BUY ? SymbolInfoDouble(_Symbol, SYMBOL_ASK)
                                    : SymbolInfoDouble(_Symbol, SYMBOL_BID));
}

//+------------------------------------------------------------------+
double NormalizeLot(double lot)
{
   double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   double mn   = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double mx   = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   lot = MathFloor(lot / step + 1e-8) * step;   // 1e-8 : évite 0.02/0.01 = 1.9999 -> 0.01
   lot = MathMax(mn, MathMin(mx, lot));
   int dec = (int)MathMax(0, MathCeil(-MathLog10(step) - 1e-9));   // 0.01 -> 2, 0.001 -> 3
   return(NormalizeDouble(lot, dec));
}
//+------------------------------------------------------------------+
