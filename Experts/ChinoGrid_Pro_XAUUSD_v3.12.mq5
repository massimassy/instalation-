//+------------------------------------------------------------------+
//|                                       ChinoGrid_Pro_XAUUSD.mq5   |
//|  v3.12 - Reprend TOUS les paramètres du set CHINO GOLD EA         |
//|  (mêmes noms Inp_xxx : le fichier .set original se charge tel quel)|
//|                                                                  |
//| CHANGELOG                                                        |
//|  v3.12 : corrections ÉLEVÉ (mql5-silent-failure-hunter)          |
//|   - suppression d'ordre stop testée et loggée (Scan,             |
//|     DeletePendings, remplacement) ; plus de 2e stop si la        |
//|     suppression de l'ancien a échoué                             |
//|   - clôture : nombre de positions restantes vérifié ; si la      |
//|     clôture est incomplète, elle est loggée et ni le délai       |
//|     Inp_NextTime ni l'arrêt Inp_Over ne sont déclenchés          |
//|     (la clôture est retentée au tick suivant)                    |
//|  v3.11 : fusion avec GoldBasket v1.00                            |
//|   - trailing stop par côté : l'objectif Inp_StopProfit (x nb     |
//|     d'ordres si Inp_Profit) ACTIVE le trailing au lieu de fermer ;|
//|     le côté est fermé si son profit recule de Ext_TrailDistance $ |
//|     depuis son plus haut (Ext_TrailOn = false -> comme v3.10)    |
//|   - journal CSV des décisions (Include/DecisionLog.mqh) :        |
//|     ordres stop placés / refusés / déclenchés, clôtures + raison |
//|  v3.10 : version de départ                                       |
//+------------------------------------------------------------------+
#property copyright "ChinoGrid Pro"
#property version   "3.12"
#property description "Buy Stop / Sell Stop suiveurs des deux côtés + grille martingale."
#property description "Noms des paramètres identiques au set CHINO GOLD EA (Inp_xxx)."

#include <Trade\Trade.mqh>
#include "..\Include\DecisionLog.mqh"

#define SIDE_BUY  0
#define SIDE_SELL 1

//==================================================================
//      PARAMÈTRES ORIGINAUX (noms identiques au fichier .set)
//==================================================================
input group "=== Filtres de prix (B以上不开 / S以下不开) ==="
input double Inp_On_top_of_this_price_not_Buy_first_order  = 0.0;   // Pas de 1er BUY au-dessus de ce prix (0 = off)
input double Inp_On_under_of_this_price_not_Sell_first_order = 0.0; // Pas de 1er SELL en dessous de ce prix (0 = off)
input double Inp_On_top_of_this_price_not_Buy_order        = 0.0;   // Pas d'ajout BUY au-dessus de ce prix (0 = off)
input double Inp_On_under_of_this_price_not_Sell_order     = 0.0;   // Pas d'ajout SELL en dessous de ce prix (0 = off)
input string Inp_Limit_StartTime = "00:00";  // Début de la plage où les filtres de prix s'appliquent (限价开始时间)
input string Inp_Limit_StopTime  = "24:00";  // Fin de la plage où les filtres de prix s'appliquent (限价结束时间)

input group "=== Protections et cycles ==="
input bool   Inp_CloseBuySell       = true;  // Protection contre-tendance : clôture globale BUY+SELL à Inp_CloseAll (逆势保护开关)
input bool   Inp_HomeopathyCloseAll = true;  // Protection tendance : si un côté perd >= Inp_MaxLossCloseAll, le côté gagnant n'est plus fermé seul (顺势保护开关)
input bool   Inp_Homeopathy         = false; // En verrouillage complet (lots BUY = SELL), ajouts dans le sens de la tendance (完全对锁时挂上顺势开关)
input bool   Inp_Over               = false; // Arrêter après une clôture globale (平仓后停止交易)
input int    Inp_NextTime           = 0;     // Secondes avant un nouveau cycle après clôture globale (整体平仓后多少秒后新局)
input double Inp_Money              = 0.0;   // Perte flottante pour passer aux 2e paramètres (浮亏多少启用第二参数, 0 = off)

input group "=== Distances (points) ==="
input int    Inp_FirstStep          = 200;   // Distance du 1er ordre stop (首单距离)
input int    Inp_MinDistance        = 900;   // Écart minimal entre ordres de la grille (最小距离)
input int    Inp_TwoMinDistance     = 1300;  // 2e écart minimal (第二最小距离)
input int    Inp_StepTrallOrders    = 5;     // Pas de suivi des ordres en attente (挂单追踪点数)
input int    Inp_Step               = 220;   // Distance de l'ordre d'ajout suiveur (补单间距)
input int    Inp_TwoStep            = 220;   // 2e distance de l'ordre d'ajout (第二补单间距)

input group "=== Ouvertures ==="
input int    Inp_OpenMode           = 3;     // 3 = sans délai de bougie (délai Inp_sleep seul) ; autre = 1 ouverture par bougie + délai
input ENUM_TIMEFRAMES Inp_TimeZone  = PERIOD_M1; // Timeframe des bougies d'ouverture (开单时区)
input int    Inp_sleep              = 100;   // Délai min. entre deux ouvertures d'un même côté, en secondes (开单时间间距)

input group "=== Pertes et lots ==="
input double Inp_MaxLoss            = 100000.0; // Perte d'un côté au-delà de laquelle on n'ajoute plus (单边浮亏超过多少不继续加仓)
input double Inp_MaxLossCloseAll    = 50.0;  // Seuil de perte d'un côté qui active la protection tendance (单边平仓限制)
input double Inp_lot                = 0.01;  // Lot de départ (起始手数)
input double Inp_Maxlot             = 10.0;  // Lot max par ordre (最大开单手数)
input double Inp_PlusLot            = 0.0;   // Lot ajouté à chaque niveau (累加手数)
input double Inp_K_Lot              = 1.2;   // Multiplicateur de lot (倍率)
input int    Inp_DigitsLot          = 2;     // Décimales du lot (下单量的小数位)

input group "=== Sorties ==="
input double Inp_CloseAll           = 0.5;   // Profit global BUY+SELL pour tout fermer (整体平仓金额)
input bool   Inp_Profit             = true;  // Objectif d'un côté x nombre d'ordres (单边平仓金额累加开关)
input double Inp_StopProfit         = 2.0;   // Profit d'un côté pour fermer ce côté (单边平仓金额)
input double Inp_StopLoss           = 0.0;   // Perte d'un côté pour fermer ce côté (止损金额, 0 = off)

input group "=== Divers ==="
input long   Inp_Magic              = 9527;  // Magic number
input int    Inp_Totals             = 50;    // Nombre max d'ordres au total (最大单量)
input int    Inp_MaxSpread          = 600;   // Spread max (points)
input int    Inp_Leverage           = 100;   // Levier minimum du compte requis
input string Inp_EA_StartTime       = "00:00"; // Début des nouveaux cycles (heure serveur)
input string Inp_EA_StopTime        = "24:00"; // Fin des nouveaux cycles (heure serveur)
input color  Inp_clr1               = (color)7451452; // Couleur du texte du panneau
input color  Inp_clr2               = (color)3937500; // Couleur des titres du panneau
input string Inp_Com_1              = "telegram @jdp76"; // Commentaire des ordres
input string Inp_Com_2              = "telegram @jdp76"; // Texte affiché sur le panneau

//==================================================================
//   EXÉCUTION (hors set original)
//==================================================================
input group "=== Exécution ==="
input double Ext_CommissionPerLot   = 0.0;   // Commission aller-retour estimée par lot
input int    Ext_Slippage           = 30;    // Slippage max (points)

input group "=== Trailing stop par côté (v3.11) ==="
input bool   Ext_TrailOn            = true;  // Trailing : l'objectif du côté active le trailing au lieu de fermer
input double Ext_TrailDistance      = 1.0;   // Recul max du profit du côté depuis son plus haut ($)

//==================================================================
//                         VARIABLES
//==================================================================
struct SideInfo
{
   int      count;
   double   lots;
   double   profit;
   double   minPrice;
   double   maxPrice;
   datetime lastOpen;
   ulong    pendTicket;
   double   pendPrice;
   double   pendVolume;
   int      pendCount;
};

CTrade   trade;
SideInfo S[2];
bool     g_halted          = false;
string   g_haltReason      = "";
datetime g_lastFullClose   = 0;
int      g_dayOfYear       = -1;
double   g_dayStartBalance = 0.0;
bool     g_dayLossBlocked  = false;
string   g_status          = "";
string   g_prefix          = "CGP_";
CDecisionLog journal;
bool     g_trailActive[2]  = {false, false}; // trailing activé par côté
double   g_trailPeak[2]    = {0.0, 0.0};     // plus haut profit du côté depuis l'activation
string   g_lastRefusal[2]  = {"", ""};       // évite de répéter le même refus dans le journal

//==================================================================
//                         UTILITAIRES
//==================================================================
int ParseTime(string s)
{
   string parts[];
   if(StringSplit(s, ':', parts) < 2) return 0;
   return (int)StringToInteger(parts[0]) * 60 + (int)StringToInteger(parts[1]);
}

bool InWindow(string startStr, string stopStr)
{
   int a = ParseTime(startStr), b = ParseTime(stopStr);
   MqlDateTime dt; TimeToStruct(TimeCurrent(), dt);
   int m = dt.hour * 60 + dt.min;
   if(a == b) return true;
   if(a < b)  return (m >= a && m < b);
   return (m >= a || m < b);
}

double NormPrice(double p)
{
   double ts = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(ts <= 0.0) return NormalizeDouble(p, _Digits);
   return NormalizeDouble(MathRound(p / ts) * ts, _Digits);
}

double NormLot(double lot)
{
   double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   double mn   = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double mx   = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   lot = NormalizeDouble(lot, Inp_DigitsLot);           // arrondi comme l'original
   if(step > 0.0) lot = MathRound(lot / step) * step;   // compatibilité broker
   lot = MathMin(lot, MathMin(mx, Inp_Maxlot));
   lot = MathMax(lot, mn);
   return NormalizeDouble(lot, 8);
}

double CalcLot(int n)
{
   return NormLot(Inp_lot * MathPow(Inp_K_Lot, n) + Inp_PlusLot * n);
}

string SideName(int s) { return (s == SIDE_BUY) ? "BUY" : "SELL"; }

bool IsOurs(string sym, long magic) { return (sym == _Symbol && magic == Inp_Magic); }

bool SpreadOK()
{
   if(Inp_MaxSpread <= 0) return true;
   return (SymbolInfoInteger(_Symbol, SYMBOL_SPREAD) <= Inp_MaxSpread);
}

bool LeverageOK()
{
   if(Inp_Leverage <= 0) return true;
   return (AccountInfoInteger(ACCOUNT_LEVERAGE) >= Inp_Leverage);
}

bool MarginOK(int side, double lot, double price)
{
   double margin = 0.0;
   ENUM_ORDER_TYPE t = (side == SIDE_BUY) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   if(!OrderCalcMargin(t, _Symbol, lot, price, margin)) return false;
   return (AccountInfoDouble(ACCOUNT_MARGIN_FREE) > margin * 1.2);
}

bool Locked()
{
   double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   return (S[SIDE_BUY].count > 0 && S[SIDE_SELL].count > 0 &&
           MathAbs(S[SIDE_BUY].lots - S[SIDE_SELL].lots) < step * 0.5);
}

//==================================================================
//                 LECTURE DES POSITIONS / ORDRES
//==================================================================
void Scan()
{
   for(int s = 0; s < 2; s++)
   {
      S[s].count = 0; S[s].lots = 0.0; S[s].profit = 0.0;
      S[s].minPrice = DBL_MAX; S[s].maxPrice = 0.0; S[s].lastOpen = 0;
      S[s].pendTicket = 0; S[s].pendPrice = 0.0; S[s].pendVolume = 0.0; S[s].pendCount = 0;
   }

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong t = PositionGetTicket(i);
      if(t == 0) continue;
      if(!IsOurs(PositionGetString(POSITION_SYMBOL), PositionGetInteger(POSITION_MAGIC))) continue;
      int s = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) ? SIDE_BUY : SIDE_SELL;
      double vol = PositionGetDouble(POSITION_VOLUME);
      double op  = PositionGetDouble(POSITION_PRICE_OPEN);
      S[s].count++;
      S[s].lots   += vol;
      S[s].profit += PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP)
                     - Ext_CommissionPerLot * vol;
      if(op < S[s].minPrice) S[s].minPrice = op;
      if(op > S[s].maxPrice) S[s].maxPrice = op;
      datetime ot = (datetime)PositionGetInteger(POSITION_TIME);
      if(ot > S[s].lastOpen) S[s].lastOpen = ot;
   }

   for(int i = OrdersTotal() - 1; i >= 0; i--)
   {
      ulong t = OrderGetTicket(i);
      if(t == 0) continue;
      if(!IsOurs(OrderGetString(ORDER_SYMBOL), OrderGetInteger(ORDER_MAGIC))) continue;
      ENUM_ORDER_TYPE ty = (ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      int s;
      if(ty == ORDER_TYPE_BUY_STOP)       s = SIDE_BUY;
      else if(ty == ORDER_TYPE_SELL_STOP) s = SIDE_SELL;
      else continue;
      S[s].pendCount++;
      if(S[s].pendTicket == 0)
      {
         S[s].pendTicket = t;
         S[s].pendPrice  = OrderGetDouble(ORDER_PRICE_OPEN);
         S[s].pendVolume = OrderGetDouble(ORDER_VOLUME_CURRENT);
      }
      else if(!trade.OrderDelete(t))
         Print("Échec suppression stop en double #", t, " : ", trade.ResultRetcode(), " ", trade.ResultRetcodeDescription());
   }
}

//==================================================================
//                         CLÔTURES
//==================================================================
int DeletePendings(int side)
{
   int failed = 0;
   for(int i = OrdersTotal() - 1; i >= 0; i--)
   {
      ulong t = OrderGetTicket(i);
      if(t == 0) continue;
      if(!IsOurs(OrderGetString(ORDER_SYMBOL), OrderGetInteger(ORDER_MAGIC))) continue;
      ENUM_ORDER_TYPE ty = (ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      int s = (ty == ORDER_TYPE_BUY_STOP || ty == ORDER_TYPE_BUY_LIMIT) ? SIDE_BUY : SIDE_SELL;
      if(side >= 0 && s != side) continue;
      if(!trade.OrderDelete(t))
      {
         failed++;
         Print("Échec suppression stop #", t, " : ", trade.ResultRetcode(), " ", trade.ResultRetcodeDescription());
         journal.Log("EXECUTION", "ERREUR", SideName(s), OrderGetDouble(ORDER_VOLUME_CURRENT),
                     OrderGetDouble(ORDER_PRICE_OPEN),
                     "Suppression ordre stop refusée, retcode " + IntegerToString(trade.ResultRetcode()), t);
      }
   }
   return failed;
}

int ClosePositions(int side)
{
   int remaining = 0;
   for(int attempt = 0; attempt < 3; attempt++)
   {
      remaining = 0;
      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         ulong t = PositionGetTicket(i);
         if(t == 0) continue;
         if(!IsOurs(PositionGetString(POSITION_SYMBOL), PositionGetInteger(POSITION_MAGIC))) continue;
         int s = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) ? SIDE_BUY : SIDE_SELL;
         if(side >= 0 && s != side) continue;
         if(!trade.PositionClose(t))
         {
            remaining++;
            Print("Échec clôture #", t, " : ", trade.ResultRetcode(), " ", trade.ResultRetcodeDescription());
            journal.Log("EXECUTION", "ERREUR", SideName(s), PositionGetDouble(POSITION_VOLUME), 0,
                        "Clôture refusée, retcode " + IntegerToString(trade.ResultRetcode()), t);
         }
      }
      if(remaining == 0) break;
      Sleep(300);
   }
   return remaining;
}

bool CloseAllOrders(string reason)
{
   Print("CLÔTURE GLOBALE : ", reason);
   journal.Log("SORTIE", "FERMER", "BUY+SELL", S[SIDE_BUY].lots + S[SIDE_SELL].lots,
               SymbolInfoDouble(_Symbol, SYMBOL_BID), reason);
   int leftOrders = DeletePendings(-1);
   int leftPos    = ClosePositions(-1);
   if(leftOrders > 0 || leftPos > 0)
   {
      string msg = StringFormat("CLÔTURE GLOBALE INCOMPLÈTE : %d positions et %d ordres restants, nouvel essai au tick suivant",
                                leftPos, leftOrders);
      Print(msg);
      journal.Log("SORTIE", "INCOMPLET", "BUY+SELL", 0, SymbolInfoDouble(_Symbol, SYMBOL_BID), msg);
      return false;
   }
   g_lastFullClose = TimeCurrent();
   return true;
}

void CloseSide(int side, string reason)
{
   Print("CLÔTURE ", (side == SIDE_BUY ? "BUY" : "SELL"), " : ", reason);
   journal.Log("SORTIE", "FERMER", SideName(side), S[side].lots,
               SymbolInfoDouble(_Symbol, SYMBOL_BID), reason);
   int leftOrders = DeletePendings(side);
   int leftPos    = ClosePositions(side);
   if(leftOrders > 0 || leftPos > 0)
   {
      string msg = StringFormat("CLÔTURE %s INCOMPLÈTE : %d positions et %d ordres restants, nouvel essai au tick suivant",
                                SideName(side), leftPos, leftOrders);
      Print(msg);
      journal.Log("SORTIE", "INCOMPLET", SideName(side), 0, SymbolInfoDouble(_Symbol, SYMBOL_BID), msg);
   }
}

void UpdateDay()
{
   MqlDateTime dt; TimeToStruct(TimeCurrent(), dt);
   if(dt.day_of_year != g_dayOfYear)
   {
      g_dayOfYear       = dt.day_of_year;
      g_dayStartBalance = AccountInfoDouble(ACCOUNT_BALANCE);
      g_dayLossBlocked  = false;
   }
}

//==================================================================
//            GESTION D'UN CÔTÉ (ordre stop suiveur)
//==================================================================
void ManageSide(int s, bool allowFirst, bool allowAdd)
{
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double pt  = _Point;
   int stopLvl = (int)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL);

   // 2e jeu de paramètres (Inp_Money)
   bool second  = (Inp_Money > 0.0 && (S[0].profit + S[1].profit) <= -Inp_Money);
   int  minDist = second ? Inp_TwoMinDistance : Inp_MinDistance;
   int  addDist = second ? Inp_TwoStep        : Inp_Step;

   int  n         = S[s].count;
   bool isFirst   = (n == 0);
   bool trendMode = (!isFirst && Inp_Homeopathy && Locked()); // ajout dans le sens de la tendance
   int  dist      = (isFirst || trendMode) ? Inp_FirstStep : addDist;
   dist = MathMax(dist, stopLvl + 5);

   double desired = (s == SIDE_BUY) ? NormPrice(ask + dist * pt) : NormPrice(bid - dist * pt);
   double lot     = CalcLot(n);
   bool   priceLimitsOn = InWindow(Inp_Limit_StartTime, Inp_Limit_StopTime);
   bool   blocked = false;

   if(isFirst)
   {
      if(!allowFirst) blocked = true;
      if(priceLimitsOn)
      {
         if(s == SIDE_BUY  && Inp_On_top_of_this_price_not_Buy_first_order   > 0.0 && desired > Inp_On_top_of_this_price_not_Buy_first_order)   blocked = true;
         if(s == SIDE_SELL && Inp_On_under_of_this_price_not_Sell_first_order > 0.0 && desired < Inp_On_under_of_this_price_not_Sell_first_order) blocked = true;
      }
   }
   else
   {
      if(!allowAdd) blocked = true;
      if(Inp_MaxLoss > 0.0 && S[s].profit <= -Inp_MaxLoss) blocked = true;
      if(priceLimitsOn)
      {
         if(s == SIDE_BUY  && Inp_On_top_of_this_price_not_Buy_order   > 0.0 && desired > Inp_On_top_of_this_price_not_Buy_order)   blocked = true;
         if(s == SIDE_SELL && Inp_On_under_of_this_price_not_Sell_order > 0.0 && desired < Inp_On_under_of_this_price_not_Sell_order) blocked = true;
      }
      // Délai entre ouvertures (Inp_sleep) et mode d'ouverture (Inp_OpenMode / Inp_TimeZone)
      if(Inp_sleep > 0 && TimeCurrent() - S[s].lastOpen < Inp_sleep) blocked = true;
      if(Inp_OpenMode != 3 && S[s].lastOpen >= iTime(_Symbol, Inp_TimeZone, 0)) blocked = true;
   }

   // Nombre total d'ordres (Inp_Totals)
   if(Inp_Totals > 0 && S[0].count + S[1].count >= Inp_Totals) blocked = true;

   if(blocked)
   {
      if(S[s].pendCount > 0) DeletePendings(s);
      return;
   }

   // Volume changé -> remplacer l'ordre en attente
   if(S[s].pendTicket > 0 && MathAbs(S[s].pendVolume - lot) > 1e-8)
   {
      if(!trade.OrderDelete(S[s].pendTicket))
      {
         string why = "Remplacement stop : suppression refusée, retcode " + IntegerToString(trade.ResultRetcode());
         if(g_lastRefusal[s] != why)
         {
            g_lastRefusal[s] = why;
            Print(why, " #", S[s].pendTicket);
            journal.Log("EXECUTION", "ERREUR", SideName(s), S[s].pendVolume, S[s].pendPrice, why, S[s].pendTicket);
         }
         return;   // pas de 2e ordre stop tant que l'ancien existe
      }
      S[s].pendTicket = 0;
   }

   if(S[s].pendTicket == 0)
   {
      if(!isFirst)
      {
         if(trendMode)
         {  // tendance : BUY au-dessus du plus haut BUY, SELL sous le plus bas SELL
            if(s == SIDE_BUY  && desired < S[s].maxPrice + minDist * pt) return;
            if(s == SIDE_SELL && desired > S[s].minPrice - minDist * pt) return;
         }
         else
         {  // contre-tendance : BUY sous le plus bas BUY, SELL au-dessus du plus haut SELL
            if(s == SIDE_BUY  && desired > S[s].minPrice - minDist * pt) return;
            if(s == SIDE_SELL && desired < S[s].maxPrice + minDist * pt) return;
         }
      }
      if(!MarginOK(s, lot, desired))
      {
         g_status = "Marge insuffisante pour " + DoubleToString(lot, 2) + " lot";
         if(g_lastRefusal[s] != g_status)
         {
            g_lastRefusal[s] = g_status;
            journal.Log("FILTRE", "IGNORER", SideName(s), lot, desired, g_status);
         }
         return;
      }
      bool ok = (s == SIDE_BUY)
                ? trade.BuyStop (lot, desired, _Symbol, 0, 0, ORDER_TIME_GTC, 0, Inp_Com_1)
                : trade.SellStop(lot, desired, _Symbol, 0, 0, ORDER_TIME_GTC, 0, Inp_Com_1);
      if(!ok)
      {
         Print("Échec ordre en attente : ", trade.ResultRetcode(), " ", trade.ResultRetcodeDescription());
         string why = "Ordre stop refusé, retcode " + IntegerToString(trade.ResultRetcode());
         if(g_lastRefusal[s] != why)
         {
            g_lastRefusal[s] = why;
            journal.Log("EXECUTION", "ERREUR", SideName(s), lot, desired, why);
         }
      }
      else
      {
         g_lastRefusal[s] = "";
         journal.Log("SIGNAL", "PLACER", SideName(s), lot, desired,
                     (isFirst ? "1er ordre stop du cycle" : (trendMode ? "Ajout tendance" : "Ajout grille"))
                     + StringFormat(" niveau %d, distance %d pts, lot = %.2f x %.2f^%d + %.2f x %d",
                                    n, dist, Inp_lot, Inp_K_Lot, n, Inp_PlusLot, n),
                     trade.ResultOrder());
      }
   }
   else
   {
      // Suivi : BUY STOP descend avec le prix, SELL STOP monte avec le prix
      double step = MathMax(Inp_StepTrallOrders, 1) * pt;
      if(s == SIDE_BUY && desired < S[s].pendPrice - step)
         trade.OrderModify(S[s].pendTicket, desired, 0, 0, ORDER_TIME_GTC, 0);
      if(s == SIDE_SELL && desired > S[s].pendPrice + step)
         trade.OrderModify(S[s].pendTicket, desired, 0, 0, ORDER_TIME_GTC, 0);
   }
}

//==================================================================
//                         PANNEAU
//==================================================================
void SetLabel(int row, string text, color clr)
{
   string name = g_prefix + IntegerToString(row);
   if(ObjectFind(0, name) < 0)
   {
      ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_XDISTANCE, 10);
      ObjectSetInteger(0, name, OBJPROP_YDISTANCE, 20 + row * 18);
      ObjectSetInteger(0, name, OBJPROP_FONTSIZE, 10);
      ObjectSetString (0, name, OBJPROP_FONT, "Arial");
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   }
   ObjectSetString (0, name, OBJPROP_TEXT, text);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
}

void Panel()
{
   double bal = AccountInfoDouble(ACCOUNT_BALANCE);
   double eq  = AccountInfoDouble(ACCOUNT_EQUITY);
   string state = g_halted ? ("ARRÊTÉ : " + g_haltReason)
                : (g_status != "" ? g_status : "En marche");
   SetLabel(0, "ChinoGrid Pro v3.12   " + Inp_Com_2, Inp_clr2);
   SetLabel(1, "Solde : " + DoubleToString(bal, 2) + "   Équité : " + DoubleToString(eq, 2), Inp_clr1);
   SetLabel(2, "BUY  : " + IntegerToString(S[SIDE_BUY].count) + " ordres  " + DoubleToString(S[SIDE_BUY].lots, 2)
               + " lots  P/L " + DoubleToString(S[SIDE_BUY].profit, 2), Inp_clr1);
   SetLabel(3, "SELL : " + IntegerToString(S[SIDE_SELL].count) + " ordres  " + DoubleToString(S[SIDE_SELL].lots, 2)
               + " lots  P/L " + DoubleToString(S[SIDE_SELL].profit, 2), Inp_clr1);
   SetLabel(4, "Total P/L : " + DoubleToString(S[0].profit + S[1].profit, 2)
               + "   Spread : " + IntegerToString((int)SymbolInfoInteger(_Symbol, SYMBOL_SPREAD)), Inp_clr1);
   SetLabel(5, state, Inp_clr2);
}

//==================================================================
//                         ÉVÉNEMENTS
//==================================================================
int OnInit()
{
   if((ENUM_ACCOUNT_MARGIN_MODE)AccountInfoInteger(ACCOUNT_MARGIN_MODE) != ACCOUNT_MARGIN_MODE_RETAIL_HEDGING)
   {
      Alert("ChinoGrid Pro : un compte en mode HEDGING est requis.");
      return INIT_FAILED;
   }
   if(Inp_K_Lot < 1.0 || Inp_lot <= 0.0 || Inp_MinDistance <= 0)
   {
      Alert("ChinoGrid Pro : paramètres invalides (K_Lot >= 1, lot > 0, MinDistance > 0).");
      return INIT_PARAMETERS_INCORRECT;
   }
   if(Ext_TrailOn && Inp_StopProfit > 0.0 && (Ext_TrailDistance <= 0.0 || Ext_TrailDistance >= Inp_StopProfit))
   {
      Alert("ChinoGrid Pro : Ext_TrailDistance doit être > 0 et < Inp_StopProfit, sinon un côté peut fermer en perte.");
      return INIT_PARAMETERS_INCORRECT;
   }
   if(!LeverageOK())
      Alert("ChinoGrid Pro : levier du compte inférieur à Inp_Leverage (", Inp_Leverage, "). Aucun nouveau cycle ne sera ouvert.");

   trade.SetExpertMagicNumber((ulong)Inp_Magic);
   trade.SetDeviationInPoints(Ext_Slippage);
   trade.SetTypeFillingBySymbol(_Symbol);
   trade.SetAsyncMode(false);

   UpdateDay();
   journal.Open("ChinoGrid");
   journal.Log("INIT", "DEMARRAGE", "-", Inp_lot, SymbolInfoDouble(_Symbol, SYMBOL_BID),
               StringFormat("K_Lot %.2f, StopProfit %.2f, trailing %s / %.2f $",
                            Inp_K_Lot, Inp_StopProfit, (Ext_TrailOn ? "ON" : "OFF"), Ext_TrailDistance));
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   if(reason == REASON_REMOVE) DeletePendings(-1);
   ObjectsDeleteAll(0, g_prefix);
   journal.Log("INIT", "ARRET", "-", 0, SymbolInfoDouble(_Symbol, SYMBOL_BID),
               "Raison de l'arrêt : " + IntegerToString(reason));
   journal.Close();
}

//--- Journal : un ordre stop vient d'être déclenché (position ouverte)
void OnTradeTransaction(const MqlTradeTransaction &trans, const MqlTradeRequest &request, const MqlTradeResult &result)
{
   if(trans.type != TRADE_TRANSACTION_DEAL_ADD) return;
   if(!HistoryDealSelect(trans.deal)) return;
   if(!IsOurs(HistoryDealGetString(trans.deal, DEAL_SYMBOL), HistoryDealGetInteger(trans.deal, DEAL_MAGIC))) return;
   if(HistoryDealGetInteger(trans.deal, DEAL_ENTRY) != DEAL_ENTRY_IN) return;
   string sens = (HistoryDealGetInteger(trans.deal, DEAL_TYPE) == DEAL_TYPE_BUY) ? "BUY" : "SELL";
   journal.Log("EXECUTION", "REMPLI", sens, HistoryDealGetDouble(trans.deal, DEAL_VOLUME),
               HistoryDealGetDouble(trans.deal, DEAL_PRICE), "Ordre stop déclenché", trans.position);
}

void OnTick()
{
   UpdateDay();
   Scan();
   g_status = "";
   for(int s = 0; s < 2; s++)
      if(S[s].count == 0) { g_trailActive[s] = false; g_trailPeak[s] = 0.0; }

   double total = S[SIDE_BUY].profit + S[SIDE_SELL].profit;
   int    nPos  = S[SIDE_BUY].count + S[SIDE_SELL].count;
   int    nPend = S[SIDE_BUY].pendCount + S[SIDE_SELL].pendCount;

   //--- 1. Stop d'un côté (Inp_StopLoss)
   for(int s = 0; s < 2; s++)
      if(Inp_StopLoss > 0.0 && S[s].count > 0 && S[s].profit <= -Inp_StopLoss)
      {
         CloseSide(s, "Stop du côté (" + DoubleToString(S[s].profit, 2) + ")");
         Panel(); return;
      }

   //--- 2. Clôture globale (Inp_CloseBuySell + Inp_CloseAll)
   if(Inp_CloseBuySell && nPos > 0 && Inp_CloseAll > 0.0 && total >= Inp_CloseAll)
   {
      bool fullyClosed = CloseAllOrders("Objectif global (" + DoubleToString(total, 2) + ")");
      if(fullyClosed && Inp_Over) { g_halted = true; g_haltReason = "arrêt après clôture globale (Inp_Over)"; }
      Panel(); return;
   }

   //--- 3. Clôture par côté (Inp_StopProfit / Inp_Profit)
   //    Protection tendance : si l'autre côté perd >= Inp_MaxLossCloseAll, on garde ce côté
   //    pour fermer l'ensemble ensemble à Inp_CloseAll.
   bool closed = false;
   for(int s = 0; s < 2; s++)
   {
      if(S[s].count == 0 || Inp_StopProfit <= 0.0) continue;
      int o = 1 - s;
      if(Inp_HomeopathyCloseAll && Inp_CloseBuySell && S[o].count > 0 &&
         Inp_MaxLossCloseAll > 0.0 && S[o].profit <= -Inp_MaxLossCloseAll)
      {
         // Protection tendance : le trailing repart de zéro (pas de plus haut figé)
         g_trailActive[s] = false; g_trailPeak[s] = 0.0;
         continue;
      }
      double target = Inp_StopProfit * (Inp_Profit ? S[s].count : 1);
      if(!Ext_TrailOn)
      {
         if(S[s].profit >= target)
         {
            CloseSide(s, "Objectif côté (" + DoubleToString(S[s].profit, 2) + " >= " + DoubleToString(target, 2) + ")");
            closed = true;
         }
         continue;
      }
      // Trailing stop du côté : l'objectif active, le recul ferme
      if(!g_trailActive[s])
      {
         if(S[s].profit < target) continue;
         g_trailActive[s] = true;
         g_trailPeak[s]   = S[s].profit;
         journal.Log("SORTIE", "TRAIL_ACTIF", SideName(s), S[s].lots, SymbolInfoDouble(_Symbol, SYMBOL_BID),
                     "Profit " + DoubleToString(S[s].profit, 2) + " >= objectif " + DoubleToString(target, 2)
                     + " (" + IntegerToString(S[s].count) + " ordres)");
         continue;
      }
      if(S[s].profit > g_trailPeak[s]) g_trailPeak[s] = S[s].profit;
      if(S[s].profit <= g_trailPeak[s] - Ext_TrailDistance)
      {
         CloseSide(s, "Trailing côté (" + DoubleToString(S[s].profit, 2) + " <= plus haut "
                      + DoubleToString(g_trailPeak[s], 2) + " - " + DoubleToString(Ext_TrailDistance, 2) + ")");
         closed = true;
      }
   }
   if(closed) { Panel(); return; }

   //--- 4. EA arrêté
   if(g_halted)
   {
      if(nPend > 0) DeletePendings(-1);
      Panel(); return;
   }

   //--- 5. Ouvertures
   bool spreadOK = SpreadOK();
   if(!spreadOK)     g_status = "Spread trop élevé";
   if(!LeverageOK()) g_status = "Levier insuffisant";
   bool allowFirst = spreadOK && LeverageOK()
                     && InWindow(Inp_EA_StartTime, Inp_EA_StopTime)
                     && (TimeCurrent() - g_lastFullClose >= Inp_NextTime);
   bool allowAdd   = spreadOK;

   ManageSide(SIDE_BUY,  allowFirst, allowAdd);
   ManageSide(SIDE_SELL, allowFirst, allowAdd);

   Panel();
}
//+------------------------------------------------------------------+
