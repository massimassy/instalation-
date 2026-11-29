---
name: mql5-ea
description: Créer ou modifier un Expert Advisor MT5 en MQL5 (grille, martingale, hedging, DCA, XAUUSD). À utiliser dès qu'on parle d'EA, de robot MT5, de .mq5 ou de .set.
---

# Créer / modifier un EA MQL5

## Squelette de départ
```mql5
//+------------------------------------------------------------------+
//| NomEA_v1.00.mq5                                                  |
//| CHANGELOG                                                        |
//|  v1.00 : version initiale                                        |
//+------------------------------------------------------------------+
#property copyright "Mon nom"
#property version   "1.00"
#include <Trade\Trade.mqh>

input group "=== Général ==="
input ulong  InpMagic   = 202611;   // Magic Number
input double InpLot     = 0.01;     // Lot de départ

CTrade trade;

int OnInit()
{
   trade.SetExpertMagicNumber(InpMagic);
   trade.SetTypeFillingBySymbol(_Symbol);
   return(INIT_SUCCEEDED);
}

void OnTick()
{
   // logique ici
}

double NormalizeLot(double lot)
{
   double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   double mn   = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double mx   = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   lot = MathFloor(lot / step) * step;
   return(MathMax(mn, MathMin(mx, lot)));
}
```

## Étapes
1. Partir de la dernière version de l'EA (voir CLAUDE.md).
2. Écrire le code complet, compilable.
3. Lancer l'agent `mql5-reviewer`.
4. Donner les réglages de backtest : XAUUSD, timeframe, période, « Every tick based on real ticks », dépôt.

## Licence / date d'expiration (si demandée)
```mql5
datetime ExpiryDate = D'2026.12.31 23:59';
if(TimeCurrent() > ExpiryDate) { Alert("Licence expirée"); ExpertRemove(); return; }
```
