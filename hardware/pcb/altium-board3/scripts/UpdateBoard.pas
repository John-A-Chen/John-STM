{ Desk Cube board 3: buttons and USB-C move to the back, the board gets a cut-out under
  each button, the clock chip and the power header are placed and wired, and the
  silkscreen and net colours are redone. The changes are listed in UpdateBoard.txt.
  Run UsbPairAndClock and Design, Import Changes first. It only runs once.
  Then run TidyBoard, which makes the small fixes listed in TidyBoard.txt that came out
  of Altium's rule check, and MoveButtons, which puts boot and reset either side of
  the USB port. LastSteps runs TrimGround, which steps the ground copper round the
  cut-outs, and VbatVias. The mask and USB pair rules are set in Design, Rules. }

Const
    Base = 'C:\Users\John\Documents\GitHub\John STM\hardware\pcb\altium-board3\';

Var
    B : IPCB_Board;
    LogLines, Jobs, F : TStringList;

Procedure Note(S : String);
Begin
    LogLines.Add(S);
    LogLines.SaveToFile(Base + 'scripts\UpdateBoard.log');
End;

{ the parts of one line, split at the semicolons }
Procedure Cut(S : String);
Var I : Integer; W : String;
Begin
    F.Clear;
    W := '';
    For I := 1 To Length(S) Do
    Begin
        If Copy(S, I, 1) = ';' Then
        Begin
            F.Add(W);
            W := '';
        End
        Else W := W + Copy(S, I, 1);
    End;
    F.Add(W);
End;

Function Num(I : Integer) : Double;
Begin
    Result := StrToFloat(F[I]);
End;

Function MM(I : Integer) : TCoord;
Begin
    Result := MMsToCoord(StrToFloat(F[I]));
End;

Function PX(I : Integer) : TCoord;
Begin
    Result := B.XOrigin + MMsToCoord(StrToFloat(F[I]));
End;

Function PY(I : Integer) : TCoord;
Begin
    Result := B.YOrigin + MMsToCoord(StrToFloat(F[I]));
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

Function NetCalled(S : String) : IPCB_Net;
Var It : IPCB_BoardIterator; Q : IPCB_Net;
Begin
    Result := Nil;
    It := B.BoardIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eNetObject));
    It.AddFilter_LayerSet(AllLayers);
    It.AddFilter_Method(eProcessAll);
    Q := It.FirstPCBObject;
    While Q <> Nil Do
    Begin
        If Q.Name = S Then Result := Q;
        Q := It.NextPCBObject;
    End;
    B.BoardIterator_Destroy(It);
    If Result = Nil Then Note('FAILED: no net ' + S);
End;

Function PartCalled(S : String) : IPCB_Component;
Var It : IPCB_BoardIterator; Q : IPCB_Component;
Begin
    Result := Nil;
    It := B.BoardIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eComponentObject));
    It.AddFilter_LayerSet(AllLayers);
    It.AddFilter_Method(eProcessAll);
    Q := It.FirstPCBObject;
    While Q <> Nil Do
    Begin
        If Q.Name.Text = S Then Result := Q;
        Q := It.NextPCBObject;
    End;
    B.BoardIterator_Destroy(It);
    If Result = Nil Then Note('FAILED: no part ' + S);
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

{ ---- cut-outs: three notches in the top edge, 4.9 mm wide, 1.95 mm deep }

Procedure Corner(I : Integer; X, Y : Double);
Var S : TPolySegment;
Begin
    S := TPolySegment;
    S.Kind := ePolySegmentLine;
    S.vx := B.XOrigin + MMsToCoord(X);
    S.vy := B.YOrigin + MMsToCoord(Y);
    B.BoardOutline.Segments[I] := S;
End;

Procedure Bend(I : Integer; X, Y, CX, CY, A1, A2 : Double);
Var S : TPolySegment;
Begin
    S := TPolySegment;
    S.Kind := ePolySegmentArc;
    S.vx := B.XOrigin + MMsToCoord(X);
    S.vy := B.YOrigin + MMsToCoord(Y);
    S.cx := B.XOrigin + MMsToCoord(CX);
    S.cy := B.YOrigin + MMsToCoord(CY);
    S.Radius := MMsToCoord(4);
    S.Angle1 := A1;
    S.Angle2 := A2;
    B.BoardOutline.Segments[I] := S;
End;

Procedure Notch(I : Integer; X : Double);
Begin
    Corner(I, X + 2.45, 45);
    Corner(I + 1, X + 2.45, 43.05);
    Corner(I + 2, X - 2.45, 43.05);
    Corner(I + 3, X - 2.45, 45);
End;

Procedure CutOuts;
Begin
    B.BoardOutline.BeginModify;
    B.BoardOutline.PointCount := 20;
    Corner(0, 4, 0);
    Bend(1, 41, 0, 41, 4, 270, 360);
    Corner(2, 45, 4);
    Bend(3, 45, 41, 41, 41, 0, 90);
    Corner(4, 41, 45);
    Notch(5, 34.2);
    Notch(9, 22.5);
    Notch(13, 10.8);
    Bend(17, 4, 45, 4, 41, 90, 180);
    Corner(18, 0, 41);
    Bend(19, 0, 4, 4, 4, 180, 270);
    B.BoardOutline.EndModify;
    B.BoardOutline.Invalidate;
    B.BoardOutline.Rebuild;
    B.BoardOutline.Validate;
    Note('cut-outs made');
End;

{ ---- copper }

Procedure TakeOff;
Var Lines, Holes : TStringList; It : IPCB_BoardIterator; O : IPCB_Primitive; L : TInterfaceList; I : Integer; K, Swapped : String;
Begin
    Lines := TStringList.Create;
    Holes := TStringList.Create;
    For I := 0 To Jobs.Count - 1 Do
    Begin
        Cut(Jobs[I]);
        If F[0] = 'T-' Then Lines.Add(F[1]);
        If F[0] = 'V-' Then Holes.Add(F[1]);
    End;
    L := TInterfaceList.Create;
    It := B.BoardIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eTrackObject, eViaObject));
    It.AddFilter_LayerSet(MkSet(eTopLayer, eBottomLayer, eMultiLayer));
    It.AddFilter_Method(eProcessAll);
    O := It.FirstPCBObject;
    While O <> Nil Do
    Begin
        If (Not O.InComponent) And (Not O.InPolygon) Then
        Begin
            If O.ObjectId = eViaObject Then
            Begin
                If Holes.IndexOf(IntToStr(O.X) + ',' + IntToStr(O.Y)) >= 0 Then L.Add(O);
            End
            Else
            Begin
                If O.Layer = eTopLayer Then K := 'T' Else K := 'B';
                Swapped := K + IntToStr(O.X2) + ',' + IntToStr(O.Y2) + ',' + IntToStr(O.X1) + ',' + IntToStr(O.Y1);
                K := K + IntToStr(O.X1) + ',' + IntToStr(O.Y1) + ',' + IntToStr(O.X2) + ',' + IntToStr(O.Y2);
                If (Lines.IndexOf(K) >= 0) Or (Lines.IndexOf(Swapped) >= 0) Then L.Add(O);
            End;
        End;
        O := It.NextPCBObject;
    End;
    B.BoardIterator_Destroy(It);
    For I := 0 To L.Count - 1 Do B.RemovePCBObject(L.Items[I]);
    Note('old copper off: ' + IntToStr(L.Count) + ' of ' + IntToStr(Lines.Count + Holes.Count));
End;

{ P;part;back;pad A;pad B;middle of A and B;where A should be }
Procedure MovePart;
Var C : IPCB_Component; A, Z : IPCB_Pad; K : Integer; Done : Boolean;
Begin
    C := PartCalled(F[1]);
    If C = Nil Then Exit;
    Starts(C);
    If (F[2] = '1') And (C.Layer <> eBottomLayer) Then C.Layer := eBottomLayer;
    Done := False;
    For K := 0 To 3 Do
        If Not Done Then
        Begin
            If K > 0 Then C.Rotation := C.Rotation + 90;
            A := PadOf(C, F[3]);
            Z := PadOf(C, F[4]);
            C.MoveByXY(PX(5) - (A.X + Z.X) Div 2, PY(6) - (A.Y + Z.Y) Div 2);
            A := PadOf(C, F[3]);
            Done := (Abs(A.X - PX(7)) < MMsToCoord(0.06)) And (Abs(A.Y - PY(8)) < MMsToCoord(0.06));
        End;
    Ends(C);
    If Not Done Then Note('FAILED: ' + F[1] + ' does not line up')
    Else Note(F[1] + ' placed, turned ' + FloatToStr(C.Rotation));
End;

{ S;part;pad;middle Y;height: keeps the button's pads clear of the cut-out }
Procedure TrimPad;
Var C : IPCB_Component; P : IPCB_Pad;
Begin
    C := PartCalled(F[1]);
    P := PadOf(C, F[2]);
    Starts(P);
    If (Round(P.Rotation) Mod 180) = 90 Then P.TopXSize := MM(4) Else P.TopYSize := MM(4);
    P.Y := PY(3);
    Ends(P);
End;

Procedure Trace;
Var T : IPCB_Track;
Begin
    T := PCBServer.PCBObjectFactory(eTrackObject, eNoDimension, eCreate_Default);
    If F[2] = 'T' Then T.Layer := eTopLayer Else T.Layer := eBottomLayer;
    T.X1 := PX(3); T.Y1 := PY(4);
    T.X2 := PX(5); T.Y2 := PY(6);
    T.Width := MM(7);
    T.Net := NetCalled(F[1]);
    PutOn(T);
End;

Procedure OneVia;
Var A : IPCB_Via;
Begin
    A := PCBServer.PCBObjectFactory(eViaObject, eNoDimension, eCreate_Default);
    A.X := PX(2); A.Y := PY(3);
    A.Size := MMsToCoord(0.5);
    A.HoleSize := MMsToCoord(0.3);
    A.LowLayer := eTopLayer;
    A.HighLayer := eBottomLayer;
    A.Net := NetCalled(F[1]);
    PutOn(A);
End;

{ ---- silkscreen }

Procedure DrawingUp;
Var It : IPCB_BoardIterator; O : IPCB_Primitive; L : TInterfaceList; I : Integer;
Begin
    L := TInterfaceList.Create;
    It := B.BoardIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eTrackObject, eArcObject));
    It.AddFilter_LayerSet(MkSet(eBottomOverlay));
    It.AddFilter_Method(eProcessAll);
    O := It.FirstPCBObject;
    While O <> Nil Do
    Begin
        If Not O.InComponent Then L.Add(O);
        O := It.NextPCBObject;
    End;
    B.BoardIterator_Destroy(It);
    For I := 0 To L.Count - 1 Do
    Begin
        O := L.Items[I];
        Starts(O);
        O.MoveByXY(0, MMsToCoord(1));
        Ends(O);
    End;
    Note('drawing moved up, lines: ' + IntToStr(L.Count));
End;

Procedure ClearOutline;
Var C : IPCB_Component; It : IPCB_GroupIterator; O : IPCB_Primitive; L : TInterfaceList; I : Integer;
Begin
    C := PartCalled(F[1]);
    If C = Nil Then Exit;
    L := TInterfaceList.Create;
    It := C.GroupIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eTrackObject, eArcObject));
    O := It.FirstPCBObject;
    While O <> Nil Do
    Begin
        If (O.Layer = eTopOverlay) Or (O.Layer = eBottomOverlay) Then L.Add(O);
        O := It.NextPCBObject;
    End;
    C.GroupIterator_Destroy(It);
    Starts(C);
    For I := 0 To L.Count - 1 Do
    Begin
        C.RemovePCBObject(L.Items[I]);
        B.RemovePCBObject(L.Items[I]);
    End;
    Ends(C);
End;

Procedure IntoPart(O : IPCB_Primitive);
Var C : IPCB_Component;
Begin
    O.Layer := eBottomOverlay;
    If F[1] = '' Then
    Begin
        PutOn(O);
        Exit;
    End;
    C := PartCalled(F[1]);
    If C.Layer = eTopLayer Then O.Layer := eTopOverlay;
    B.AddPCBObject(O);
    C.AddPCBObject(O);
    PCBServer.SendMessageToRobots(C.I_ObjectAddress, c_Broadcast, PCBM_BoardRegisteration, O.I_ObjectAddress);
End;

Procedure OutlineLine;
Var T : IPCB_Track;
Begin
    T := PCBServer.PCBObjectFactory(eTrackObject, eNoDimension, eCreate_Default);
    T.X1 := PX(2); T.Y1 := PY(3);
    T.X2 := PX(4); T.Y2 := PY(5);
    T.Width := MM(6);
    IntoPart(T);
End;

Procedure OutlineArc;
Var T : IPCB_Arc;
Begin
    T := PCBServer.PCBObjectFactory(eArcObject, eNoDimension, eCreate_Default);
    T.XCenter := PX(2); T.YCenter := PY(3);
    T.Radius := MM(4);
    T.StartAngle := Num(5);
    T.EndAngle := Num(6);
    T.LineWidth := MM(7);
    IntoPart(T);
End;

Procedure NameLabel;
Var C : IPCB_Component; R : TCoordRect;
Begin
    C := PartCalled(F[1]);
    If C = Nil Then Exit;
    Starts(C);
    C.NameOn := True;
    C.CommentOn := False;
    C.ChangeNameAutoposition(eAutoPos_Manual);
    Starts(C.Name);
    C.Name.Size := MM(5);
    C.Name.Width := MM(6);
    C.Name.Rotation := Num(4);
    R := C.Name.BoundingRectangle;
    C.Name.MoveByXY(PX(2) - (R.Left + R.Right) Div 2, PY(3) - (R.Bottom + R.Top) Div 2);
    Ends(C.Name);
    Ends(C);
End;

Procedure HideName;
Var C : IPCB_Component;
Begin
    C := PartCalled(F[1]);
    If C = Nil Then Exit;
    Starts(C);
    C.NameOn := False;
    C.CommentOn := False;
    Ends(C);
End;

Procedure Words;
Var T : IPCB_Text; R : TCoordRect;
Begin
    T := PCBServer.PCBObjectFactory(eTextObject, eNoDimension, eCreate_Default);
    T.XLocation := PX(3);
    T.YLocation := PY(4);
    T.UseTTFonts := False;
    T.Size := MM(5);
    T.Width := MM(6);
    T.Text := F[1];
    T.Rotation := 0;
    If F[2] = 'T' Then T.Layer := eTopOverlay
    Else
    Begin
        T.Layer := eBottomOverlay;
        T.MirrorFlag := True;
    End;
    PutOn(T);
    Starts(T);
    R := T.BoundingRectangle;
    T.MoveByXY(PX(3) - (R.Left + R.Right) Div 2, PY(4) - (R.Bottom + R.Top) Div 2);
    Ends(T);
End;

{ takes off the words and the plus and minus signs, so they can be put back in new places }
Procedure ClearWords;
Var It : IPCB_BoardIterator; O : IPCB_Primitive; L : TInterfaceList; I : Integer;
Begin
    L := TInterfaceList.Create;
    It := B.BoardIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eTextObject, eTrackObject));
    It.AddFilter_LayerSet(MkSet(eTopOverlay, eBottomOverlay));
    It.AddFilter_Method(eProcessAll);
    O := It.FirstPCBObject;
    While O <> Nil Do
    Begin
        If Not O.InComponent Then
        Begin
            If O.ObjectId = eTextObject Then L.Add(O)
            { the drawing is made of 0.15 mm lines, the signs of 0.2 mm ones }
            Else If O.Width > MMsToCoord(0.19) Then L.Add(O);
        End;
        O := It.NextPCBObject;
    End;
    B.BoardIterator_Destroy(It);
    For I := 0 To L.Count - 1 Do B.RemovePCBObject(L.Items[I]);
    Note('words and signs off: ' + IntToStr(L.Count));
End;

{ F-: the filled bar on a part. U-: the pin mark under C25 and the second U1 label }
Procedure ClearExtras;
Var C : IPCB_Component; It : IPCB_GroupIterator; O : IPCB_Primitive; L : TInterfaceList; I : Integer; R : TCoordRect; Off : Boolean;
Begin
    C := PartCalled(F[1]);
    L := TInterfaceList.Create;
    It := C.GroupIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eFillObject, eRegionObject, eTextObject));
    O := It.FirstPCBObject;
    While O <> Nil Do
    Begin
        Off := False;
        If O.Layer = eTopOverlay Then
        Begin
            If F[0] = 'F-' Then Off := O.ObjectId = eFillObject;
            If F[0] = 'U-' Then
            Begin
                R := O.BoundingRectangle;
                If O.ObjectId = eTextObject Then Off := (O.I_ObjectAddress <> C.Name.I_ObjectAddress) And (O.I_ObjectAddress <> C.Comment.I_ObjectAddress);
                If O.ObjectId = eRegionObject Then Off := (R.Bottom > B.YOrigin + MMsToCoord(21)) And (R.Left < B.XOrigin + MMsToCoord(31));
            End;
        End;
        If Off Then L.Add(O);
        O := It.NextPCBObject;
    End;
    C.GroupIterator_Destroy(It);
    Starts(C);
    For I := 0 To L.Count - 1 Do
    Begin
        C.RemovePCBObject(L.Items[I]);
        B.RemovePCBObject(L.Items[I]);
    End;
    Ends(C);
    Note(F[1] + ' extra marks off: ' + IntToStr(L.Count));
End;

Procedure Colours;
Var Q : IPCB_Net;
Begin
    Q := NetCalled(F[1]);
    If Q = Nil Then Exit;
    Starts(Q);
    Q.Color := StrToInt(F[2]);
    Q.OverrideColorForDraw := True;
    Ends(Q);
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

{ runs every line of the list that starts with Kind }
Procedure Each(Kind : String);
Var I, N : Integer;
Begin
    N := 0;
    For I := 0 To Jobs.Count - 1 Do
    Begin
        Cut(Jobs[I]);
        If F[0] = Kind Then
        Begin
            N := N + 1;
            If Kind = 'P' Then MovePart;
            If Kind = 'S' Then TrimPad;
            If Kind = 'T+' Then Trace;
            If Kind = 'V+' Then OneVia;
            If Kind = 'O' Then ClearOutline;
            If Kind = 'L' Then OutlineLine;
            If Kind = 'A' Then OutlineArc;
            If Kind = 'N' Then NameLabel;
            If Kind = 'H' Then HideName;
            If Kind = 'X' Then Words;
            If Kind = 'C' Then Colours;
            If Kind = 'W-' Then ClearWords;
            If (Kind = 'F-') Or (Kind = 'U-') Then ClearExtras;
        End;
    End;
    Note(Kind + ' done: ' + IntToStr(N));
End;

Function Ready : Boolean;
Begin
    LogLines := TStringList.Create;
    Jobs := TStringList.Create;
    F := TStringList.Create;
    Jobs.LoadFromFile(Base + 'scripts\UpdateBoard.txt');
    Client.ShowDocument(Client.OpenDocument('PCB', Base + 'John.PcbDoc'));
    B := PCBServer.GetPCBBoardByPath(Base + 'John.PcbDoc');
    Result := B <> Nil;
    If Not Result Then Note('FAILED: board not open');
End;

Procedure Finish;
Var D : IServerDocument;
Begin
    B.ViewManager_FullUpdate;
    D := Client.GetDocumentByPath(Base + 'John.PcbDoc');
    If D <> Nil Then D.Modified := True;
    Note('all done');
End;

Procedure UpdateBoard;
Begin
    If Not Ready Then Exit;
    If B.BoardOutline.PointCount > 12 Then
    Begin
        Note('already done');
        Exit;
    End;
    If (PartCalled('U11') = Nil) Or (NetCalled('USB_D_P') = Nil) Then Exit;
    PCBServer.PreProcess;
    CutOuts;
    TakeOff;
    Each('P');
    Each('S');
    Each('T+');
    Each('V+');
    DrawingUp;
    Each('O');
    Each('L');
    Each('A');
    Each('N');
    Each('H');
    Each('X');
    Each('C');
    PCBServer.PostProcess;
    PCBServer.PreProcess;
    PourGround;
    PCBServer.PostProcess;
    Finish;
End;

{ a small list of fixes, run after UpdateBoard }
Procedure Fixes(List : String);
Begin
    If Not Ready Then Exit;
    Jobs.LoadFromFile(Base + 'scripts\' + List);
    PCBServer.PreProcess;
    TakeOff;
    Each('P');
    Each('T+');
    Each('V+');
    Each('W-');
    Each('F-');
    Each('U-');
    Each('O');
    Each('L');
    Each('A');
    Each('N');
    Each('H');
    Each('X');
    PCBServer.PostProcess;
    PCBServer.PreProcess;
    PourGround;
    PCBServer.PostProcess;
    Finish;
End;

Procedure Turn(P : IPCB_Polygon; I : Integer; X, Y : Double);
Var S : TPolySegment;
Begin
    S := TPolySegment;
    S.Kind := ePolySegmentLine;
    S.vx := B.XOrigin + MMsToCoord(X);
    S.vy := B.YOrigin + MMsToCoord(Y);
    P.Segments[I] := S;
End;

{ steps the ground areas round the cut-outs, 0.4 mm clear, like the rest of the edge.
  Altium doesn't trim them to a new board shape, and its rule check doesn't say so }
Procedure TrimGround;
Var It : IPCB_BoardIterator; P : IPCB_Polygon; L : TInterfaceList; I, J, K, N : Integer; S, Z : TPolySegment; C, Fore, Aft : Double;
Begin
    If Not Ready Then Exit;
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
    PCBServer.PreProcess;
    For J := 0 To L.Count - 1 Do
    Begin
        P := L.Items[J];
        N := P.PointCount;
        { the long straight top edge }
        K := -1;
        For I := 0 To N - 2 Do
        Begin
            S := P.Segments[I];
            Z := P.Segments[I + 1];
            If (Abs(S.vy - Z.vy) < 100) And (S.vy > B.YOrigin + MMsToCoord(44)) And (Abs(S.vx - Z.vx) > MMsToCoord(30)) Then K := I;
        End;
        If K < 0 Then Note('area ' + IntToStr(J) + ': already trimmed')
        Else
        Begin
            S := P.Segments[K];
            Z := P.Segments[K + 1];
            Starts(P);
            P.PointCount := N + 12;
            For I := N - 1 DownTo K + 1 Do P.Segments[I + 12] := P.Segments[I];
            For I := 0 To 2 Do
            Begin
                If S.vx > Z.vx Then
                Begin
                    C := 34.2 - 11.7 * I;
                    Fore := 2.85;
                End
                Else
                Begin
                    C := 10.8 + 11.7 * I;
                    Fore := -2.85;
                End;
                Aft := -Fore;
                Turn(P, K + 1 + 4 * I, C + Fore, 44.6);
                Turn(P, K + 2 + 4 * I, C + Fore, 42.65);
                Turn(P, K + 3 + 4 * I, C + Aft, 42.65);
                Turn(P, K + 4 + 4 * I, C + Aft, 44.6);
            End;
            Ends(P);
            Note('area ' + IntToStr(J) + ': trimmed, corners ' + IntToStr(P.PointCount));
        End;
    End;
    PourGround;
    PCBServer.PostProcess;
    Finish;
End;

Procedure TidyBoard;
Begin
    Fixes('TidyBoard.txt');
End;

{ boot goes left of the USB port and reset goes right, 7.2 mm from the middle }
Procedure MoveButtons;
Begin
    Fixes('MoveButtons.txt');
End;

{ a second via beside two of the three on VBAT, which carries up to 1.5 A.
  The third, next to U5, has no room for one }
Procedure VbatVias;
Begin
    Fixes('VbatVias.txt');
End;

Procedure LastSteps;
Begin
    TrimGround;
    VbatVias;
End;
