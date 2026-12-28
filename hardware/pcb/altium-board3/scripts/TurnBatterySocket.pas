{ Desk Cube board 3: turns the battery socket P2 a quarter turn, so the plug goes in
  from the middle of the board and JP1 no longer blocks it. Pin 1 stays BAT_IN and ends
  up beside the fuse. It redraws the short BAT_IN trace, takes off the one ground via
  that pin 1 lands on, moves the labels and pours the ground again. It only runs once. }

Const
    Base = 'C:\Users\John\Documents\GitHub\John STM\hardware\pcb\altium-board3\';

Var
    B : IPCB_Board;
    LogLines : TStringList;

Procedure Note(S : String);
Begin
    LogLines.Add(S);
    LogLines.SaveToFile(Base + 'scripts\TurnBatterySocket.log');
End;

Function PX(V : Double) : TCoord;
Begin
    Result := B.XOrigin + MMsToCoord(V);
End;

Function PY(V : Double) : TCoord;
Begin
    Result := B.YOrigin + MMsToCoord(V);
End;

Procedure Starts(O : IPCB_Object);
Begin
    PCBServer.SendMessageToRobots(O.I_ObjectAddress, c_Broadcast, PCBM_BeginModify, c_NoEventData);
End;

Procedure Ends(O : IPCB_Object);
Begin
    PCBServer.SendMessageToRobots(O.I_ObjectAddress, c_Broadcast, PCBM_EndModify, c_NoEventData);
End;

Procedure PutOn(O : IPCB_Object);
Begin
    B.AddPCBObject(O);
    PCBServer.SendMessageToRobots(B.I_ObjectAddress, c_Broadcast, PCBM_BoardRegisteration, O.I_ObjectAddress);
End;

Function PadOf(C : IPCB_Component; S : String) : IPCB_Pad;
Var It : IPCB_GroupIterator; P : IPCB_Pad;
Begin
    Result := Nil;
    It := C.GroupIterator_Create;
    It.AddFilter_ObjectSet(MkSet(ePadObject));
    P := It.FirstPCBObject;
    While P <> Nil Do
    Begin
        If P.Name = S Then Result := P;
        P := It.NextPCBObject;
    End;
    C.GroupIterator_Destroy(It);
End;

Function IsAt(P : IPCB_Pad; X, Y : Double) : Boolean;
Begin
    Result := (Abs(P.X - PX(X)) < MMsToCoord(0.02)) And (Abs(P.Y - PY(Y)) < MMsToCoord(0.02));
End;

Procedure TakeOff;
Var It : IPCB_BoardIterator; O : IPCB_Primitive; L : TInterfaceList; I : Integer; Off : Boolean;
Begin
    L := TInterfaceList.Create;
    It := B.BoardIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eTrackObject, eViaObject, eTextObject));
    It.AddFilter_LayerSet(AllLayers);
    It.AddFilter_Method(eProcessAll);
    O := It.FirstPCBObject;
    While O <> Nil Do
    Begin
        Off := False;
        If (Not O.InComponent) And (Not O.InPolygon) Then
        Begin
            If O.ObjectId = eViaObject Then
                Off := (Abs(O.X - PX(1.5)) < MMsToCoord(0.05)) And (Abs(O.Y - PY(9.51)) < MMsToCoord(0.05));
            If O.ObjectId = eTextObject Then Off := (O.Layer = eBottomOverlay) And (O.Text = 'BATT');
            If O.ObjectId = eTrackObject Then
            Begin
                If O.Net <> Nil Then Off := O.Net.Name = 'BAT_IN';
                { the old plus and minus signs }
                If O.Layer = eBottomOverlay Then
                    Off := (O.Width > MMsToCoord(0.19)) And (O.X1 < PX(6)) And (O.X1 > PX(3)) And (O.Y1 > PY(5.3)) And (O.Y1 < PY(6.2));
            End;
        End;
        If Off Then L.Add(O);
        O := It.NextPCBObject;
    End;
    B.BoardIterator_Destroy(It);
    For I := 0 To L.Count - 1 Do B.RemovePCBObject(L.Items[I]);
    Note('taken off, 9 expected: ' + IntToStr(L.Count));
End;

Procedure Line(Lay : TLayer; N : IPCB_Net; X1, Y1, X2, Y2, W : Double);
Var T : IPCB_Track;
Begin
    T := PCBServer.PCBObjectFactory(eTrackObject, eNoDimension, eCreate_Default);
    T.Layer := Lay;
    T.X1 := PX(X1); T.Y1 := PY(Y1);
    T.X2 := PX(X2); T.Y2 := PY(Y2);
    T.Width := MMsToCoord(W);
    If N <> Nil Then T.Net := N;
    PutOn(T);
End;

Procedure Words(S : String; X, Y : Double);
Var T : IPCB_Text; R : TCoordRect;
Begin
    T := PCBServer.PCBObjectFactory(eTextObject, eNoDimension, eCreate_Default);
    T.XLocation := PX(X);
    T.YLocation := PY(Y);
    T.UseTTFonts := False;
    T.Size := MMsToCoord(1);
    T.Width := MMsToCoord(0.15);
    T.Text := S;
    T.Layer := eBottomOverlay;
    T.MirrorFlag := True;
    PutOn(T);
    Starts(T);
    R := T.BoundingRectangle;
    T.MoveByXY(PX(X) - (R.Left + R.Right) Div 2, PY(Y) - (R.Bottom + R.Top) Div 2);
    Ends(T);
End;

Procedure PourGround;
Var It : IPCB_BoardIterator; P : IPCB_Polygon; L : TInterfaceList; I : Integer;
Begin
    L := TInterfaceList.Create;
    It := B.BoardIterator_Create;
    It.AddFilter_ObjectSet(MkSet(ePolyObject));
    It.AddFilter_LayerSet(AllLayers);
    It.AddFilter_Method(eProcessAll);
    P := It.FirstPCBObject;
    While P <> Nil Do
    Begin
        L.Add(P);
        P := It.NextPCBObject;
    End;
    B.BoardIterator_Destroy(It);
    For I := 0 To L.Count - 1 Do
    Begin
        P := L.Items[I];
        P.SetState_CopperPourInvalid;
        P.Rebuild;
        P.CopperPourValidate;
    End;
    Note('ground areas poured: ' + IntToStr(L.Count));
End;

{ the socket sits at the board edge, so its printed outline stops 0.35 mm short of it }
Procedure TrimOutline(C : IPCB_Component);
Var It : IPCB_GroupIterator; O : IPCB_Track; Away, Cut : TInterfaceList; I : Integer; Edge : TCoord;
Begin
    Away := TInterfaceList.Create;
    Cut := TInterfaceList.Create;
    Edge := PX(0.35);
    It := C.GroupIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eTrackObject));
    O := It.FirstPCBObject;
    While O <> Nil Do
    Begin
        If O.Layer = eBottomOverlay Then
        Begin
            If (O.X1 < Edge) And (O.X2 < Edge) Then Away.Add(O)
            Else If (O.X1 < Edge) Or (O.X2 < Edge) Then Cut.Add(O);
        End;
        O := It.NextPCBObject;
    End;
    C.GroupIterator_Destroy(It);
    Starts(C);
    For I := 0 To Cut.Count - 1 Do
    Begin
        O := Cut.Items[I];
        Starts(O);
        If O.X1 < Edge Then O.X1 := Edge Else O.X2 := Edge;
        Ends(O);
    End;
    For I := 0 To Away.Count - 1 Do
    Begin
        C.RemovePCBObject(Away.Items[I]);
        B.RemovePCBObject(Away.Items[I]);
    End;
    Ends(C);
    Note('outline trimmed: ' + IntToStr(Cut.Count) + ' cut, ' + IntToStr(Away.Count) + ' taken off');
End;

Procedure Turn;
Var C : IPCB_Component; A, Z : IPCB_Pad; K : Integer; Done : Boolean; N : IPCB_Net; R : TCoordRect; Doc : IServerDocument;
Begin
    LogLines := TStringList.Create;
    Doc := Client.OpenDocument('PCB', Base + 'John.PcbDoc');
    If Doc <> Nil Then Client.ShowDocument(Doc);
    B := PCBServer.GetPCBBoardByPath(Base + 'John.PcbDoc');
    If B = Nil Then B := PCBServer.GetCurrentPCBBoard;
    If B = Nil Then Begin Note('FAILED: board not open'); Exit; End;
    If ExtractFileName(B.FileName) <> 'John.PcbDoc' Then Begin Note('FAILED: wrong board ' + B.FileName); Exit; End;
    C := B.GetPcbComponentByRefDes('P2');
    If C = Nil Then Begin Note('FAILED: no P2'); Exit; End;
    A := PadOf(C, '1');
    Z := PadOf(C, '2');
    If Not (IsAt(A, 3.5, 8.45) And IsAt(Z, 5.5, 8.45)) Then
    Begin
        Note('Stopped: P2 is not where it was, so nothing was changed');
        Exit;
    End;
    N := A.Net;
    PCBServer.PreProcess;
    TakeOff;
    Starts(C);
    Done := False;
    For K := 0 To 3 Do
        If Not Done Then
        Begin
            If K > 0 Then C.Rotation := C.Rotation + 90;
            A := PadOf(C, '1');
            Z := PadOf(C, '2');
            C.MoveByXY(PX(1.3) - (A.X + Z.X) Div 2, PY(8.85) - (A.Y + Z.Y) Div 2);
            Done := IsAt(PadOf(C, '1'), 1.3, 9.85) And IsAt(PadOf(C, '2'), 1.3, 7.85);
        End;
    C.ChangeNameAutoposition(eAutoPos_Manual);
    Starts(C.Name);
    C.Name.Rotation := 0;
    R := C.Name.BoundingRectangle;
    C.Name.MoveByXY(PX(6.4) - (R.Left + R.Right) Div 2, PY(12.75) - (R.Bottom + R.Top) Div 2);
    Ends(C.Name);
    Ends(C);
    If Done Then Note('P2 turned to ' + FloatToStr(C.Rotation)) Else Note('FAILED: P2 does not line up');
    TrimOutline(C);
    Line(eTopLayer, N, 1.3, 9.85, 1.55, 10.1, 0.508);
    Line(eTopLayer, N, 1.55, 10.1, 2.73, 10.1, 0.508);
    { plus above pin 1, minus below pin 2 }
    Line(eBottomOverlay, Nil, 0.9, 12.75, 1.7, 12.75, 0.2);
    Line(eBottomOverlay, Nil, 1.3, 12.35, 1.3, 13.15, 0.2);
    Line(eBottomOverlay, Nil, 0.9, 5.35, 1.7, 5.35, 0.2);
    Words('BATT', 3.8, 12.75);
    PCBServer.PostProcess;
    PourGround;
    B.ViewManager_FullUpdate;
    Doc := Client.GetDocumentByPath(Base + 'John.PcbDoc');
    If Doc <> Nil Then Doc.Modified := True;
    Note('finished, not saved yet');
End;
