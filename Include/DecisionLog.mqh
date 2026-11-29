//+------------------------------------------------------------------+
//| DecisionLog.mqh — journal des décisions d'un EA (CSV)            |
//| Pour chaque trade : ce qui l'a déclenché, quels contrôles ont    |
//| passé, pourquoi ce lot, quel prix a été obtenu, pourquoi sortie. |
//| Fichier : <Terminal>\Common\Files\<EA>_<Symbole>_decisions.csv   |
//+------------------------------------------------------------------+
#ifndef DECISION_LOG_MQH
#define DECISION_LOG_MQH

class CDecisionLog
{
private:
   int    m_handle;
   bool   m_tester;

public:
          CDecisionLog() : m_handle(INVALID_HANDLE), m_tester(false) {}
         ~CDecisionLog() { Close(); }

   bool Open(const string eaName)
   {
      m_tester = (bool)MQLInfoInteger(MQL_TESTER);
      string name = eaName + "_" + _Symbol + "_decisions.csv";
      m_handle = FileOpen(name, FILE_READ|FILE_WRITE|FILE_CSV|FILE_ANSI|FILE_COMMON|FILE_SHARE_READ, ';');
      if(m_handle == INVALID_HANDLE)
      {
         Print("DecisionLog : impossible d'ouvrir ", name, " erreur ", GetLastError());
         return(false);
      }
      if(FileSize(m_handle) == 0)
         FileWrite(m_handle, "Heure", "Module", "Decision", "Sens", "Lot", "Prix", "Raison", "Ticket");
      FileSeek(m_handle, 0, SEEK_END);
      return(true);
   }

   // module   : SIGNAL, FILTRE, LOT, EXECUTION, SORTIE...
   // decision : ENTRER, IGNORER, ATTENDRE, FERMER, ERREUR...
   void Log(const string module, const string decision, const string sens,
            const double lot, const double prix, const string raison, const ulong ticket = 0)
   {
      if(m_handle == INVALID_HANDLE) return;
      FileWrite(m_handle,
                TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS),
                module, decision, sens,
                DoubleToString(lot, 2),
                DoubleToString(prix, _Digits),
                raison,
                (string)ticket);
      if(!m_tester) FileFlush(m_handle);   // en backtest, on n'écrit pas à chaque ligne (plus rapide)
   }

   void Close()
   {
      if(m_handle != INVALID_HANDLE) { FileClose(m_handle); m_handle = INVALID_HANDLE; }
   }
};

#endif
//+------------------------------------------------------------------+
//| Exemple d'utilisation :                                          |
//|   #include "..\Include\DecisionLog.mqh"                          |
//|   CDecisionLog journal;                                          |
//|   OnInit()   : journal.Open("GoldTrap");                         |
//|   signal     : journal.Log("SIGNAL","ENTRER","BUY",lot,ask,      |
//|                            "Bougie verte + prix > EMA50");       |
//|   après ordre: journal.Log("EXECUTION","OK","BUY",lot,           |
//|                  trade.ResultPrice(),"retcode 10009",            |
//|                  trade.ResultOrder());                           |
//|   OnDeinit() : journal.Close();                                  |
//+------------------------------------------------------------------+
