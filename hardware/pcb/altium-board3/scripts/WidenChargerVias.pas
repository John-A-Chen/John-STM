{ Desk Cube board 3: makes the four ground vias under U9 the same size as the rest, with
  0.3 mm holes instead of 0.2 mm. JLCPCB charges extra for holes under 0.3 mm.
  The copper around each hole stays 0.5 mm wide. It stops if it doesn't find exactly four. }

Const
    Base = 'C:\Users\John\Documents\GitHub\John STM\hardware\pcb\altium-board3\';

Var
    LogLines : TStringList;

Procedure Note(S : String);
Begin
    LogLines.Add(S);
    If (Pos('FAILED', S) = 1) Or (Pos('Stopped', S) = 1) Or (Pos('finished', S) = 1) Or (Pos('saved', S) = 1) Then
        LogLines.SaveToFile(Base + 'scripts\WidenChargerVias.log');
End;

Procedure Widen;
Var B : IPCB_Board; C : IPCB_Component; It : IPCB_GroupIterator; V : IPCB_Via; L : TInterfaceList; I : Integer; Doc : IServerDocument;
Begin
    LogLines := TStringList.Create;
    Doc := Client.OpenDocument('PCB', Base + 'John.PcbDoc');
    If Doc <> Nil Then Client.ShowDocument(Doc);
    B := PCBServer.GetPCBBoardByPath(Base + 'John.PcbDoc');
    If B = Nil Then B := PCBServer.GetCurrentPCBBoard;
    If B = Nil Then Begin Note('FAILED: board not open'); Exit; End;
    If ExtractFileName(B.FileName) <> 'John.PcbDoc' Then Begin Note('FAILED: wrong board ' + B.FileName); Exit; End;
    C := B.GetPcbComponentByRefDes('U9');
    If C = Nil Then Begin Note('FAILED: no U9'); Exit; End;
    L := TInterfaceList.Create;
    It := C.GroupIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eViaObject));
    V := It.FirstPCBObject;
    While V <> Nil Do
    Begin
        If V.HoleSize < MMsToCoord(0.25) Then L.Add(V);
        V := It.NextPCBObject;
    End;
    C.GroupIterator_Destroy(It);
    Note('small vias in U9, 4 expected: ' + IntToStr(L.Count));
    If L.Count <> 4 Then Begin Note('Stopped, nothing changed'); Exit; End;
    PCBServer.PreProcess;
    For I := 0 To L.Count - 1 Do
    Begin
        V := L.Items[I];
        PCBServer.SendMessageToRobots(V.I_ObjectAddress, c_Broadcast, PCBM_BeginModify, c_NoEventData);
        V.HoleSize := MMsToCoord(0.3);
        PCBServer.SendMessageToRobots(V.I_ObjectAddress, c_Broadcast, PCBM_EndModify, c_NoEventData);
        Note('hole ' + FloatToStr(CoordToMMs(V.HoleSize)) + ' in ' + FloatToStr(CoordToMMs(V.Size)));
    End;
    PCBServer.PostProcess;
    B.ViewManager_FullUpdate;
    Doc := Client.GetDocumentByPath(Base + 'John.PcbDoc');
    If Doc <> Nil Then Doc.Modified := True;
    Note('finished, not saved yet');
End;

Procedure SaveBoard;
Var Doc : IServerDocument;
Begin
    LogLines := TStringList.Create;
    LogLines.LoadFromFile(Base + 'scripts\WidenChargerVias.log');
    Doc := Client.GetDocumentByPath(Base + 'John.PcbDoc');
    If Doc = Nil Then Begin Note('FAILED: board not open'); Exit; End;
    Doc.DoFileSave('');
    Note('saved');
End;