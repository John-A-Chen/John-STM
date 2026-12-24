{ Desk Cube board 3: shapes "John.PcbDoc" and places its parts.
  45 x 45 mm board, 4 mm corners, four M2 holes. Positions are in mm from the
  bottom left corner, seen from the front (the side that faces the screen).
  Safe to run again: it moves parts and redraws the holes. }

Const
    Base = 'C:\Users\John\Documents\GitHub\John STM\hardware\pcb\altium-board3\';
    Size = 45;
    Corner = 4;

Var
    Board : IPCB_Board;
    LogLines : TStringList;
    OX, OY : TCoord;

Procedure Note(S : String);
Begin
    LogLines.Add(S);
    LogLines.SaveToFile(Base + 'scripts\PlaceBoard.log');
End;

Function PX(V : Double) : TCoord;
Begin
    Result := OX + MMsToCoord(V);
End;

Function PY(V : Double) : TCoord;
Begin
    Result := OY + MMsToCoord(V);
End;

Function FindPart(Des : String) : IPCB_Component;
Var It : IPCB_BoardIterator; C : IPCB_Component;
Begin
    Result := Nil;
    It := Board.BoardIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eComponentObject));
    It.AddFilter_LayerSet(AllLayers);
    It.AddFilter_Method(eProcessAll);
    C := It.FirstPCBObject;
    While C <> Nil Do
    Begin
        If C.Name.Text = Des Then Result := C;
        C := It.NextPCBObject;
    End;
    Board.BoardIterator_Destroy(It);
End;

Procedure PutPart(Des : String; X, Y, Rot : Double; Back : Integer);
Var C : IPCB_Component;
Begin
    C := FindPart(Des);
    If C = Nil Then
    Begin
        Note('FAILED to find ' + Des);
        Exit;
    End;
    PCBServer.SendMessageToRobots(C.I_ObjectAddress, c_Broadcast, PCBM_BeginModify, c_NoEventData);
    If (Back = 1) And (C.Layer <> eBottomLayer) Then C.Layer := eBottomLayer;
    If (Back = 0) And (C.Layer <> eTopLayer) Then C.Layer := eTopLayer;
    { Altium flips to the back about the other axis, so turn those round }
    If Back = 1 Then Rot := Rot + 180;
    If Rot >= 360 Then Rot := Rot - 360;
    C.Rotation := Rot;
    C.MoveToXY(PX(X), PY(Y));
    C.NameOn := True;
    C.CommentOn := False;
    { on the part itself while routing; spread them out at the end }
    C.Name.Size := MMsToCoord(0.6);
    C.Name.Width := MMsToCoord(0.1);
    C.ChangeNameAutoposition(eAutoPos_CenterCenter);
    PCBServer.SendMessageToRobots(C.I_ObjectAddress, c_Broadcast, PCBM_EndModify, c_NoEventData);
End;

Procedure SetCorner(I : Integer; VX, VY : Double);
Var S : TPolySegment;
Begin
    S := TPolySegment;
    S.Kind := ePolySegmentLine;
    S.vx := PX(VX);
    S.vy := PY(VY);
    Board.BoardOutline.Segments[I] := S;
End;

{ each corner is an arc starting where the straight edge ends }
Procedure SetArc(I : Integer; VX, VY, CX, CY, A1, A2 : Double);
Var S : TPolySegment;
Begin
    S := TPolySegment;
    S.Kind := ePolySegmentArc;
    S.vx := PX(VX);
    S.vy := PY(VY);
    S.cx := PX(CX);
    S.cy := PY(CY);
    S.Radius := MMsToCoord(Corner);
    S.Angle1 := A1;
    S.Angle2 := A2;
    Board.BoardOutline.Segments[I] := S;
End;

Procedure Outline;
Var A, B : Double;
Begin
    A := Corner;
    B := Size - Corner;
    Board.BoardOutline.BeginModify;
    Board.BoardOutline.PointCount := 8;
    SetCorner(0, A, 0);
    SetArc(1, B, 0, B, A, 270, 360);
    SetCorner(2, Size, A);
    SetArc(3, Size, B, B, B, 0, 90);
    SetCorner(4, B, Size);
    SetArc(5, A, Size, A, B, 90, 180);
    SetCorner(6, 0, B);
    SetArc(7, 0, A, A, A, 180, 270);
    Board.BoardOutline.EndModify;
    Board.BoardOutline.Invalidate;
    Board.BoardOutline.Rebuild;
    Board.BoardOutline.Validate;
    Note('outline set');
End;

Procedure Hole(Name : String; X, Y : Double);
Var P : IPCB_Pad; K : IPCB_Arc;
Begin
    P := PCBServer.PCBObjectFactory(ePadObject, eNoDimension, eCreate_Default);
    P.Layer := eMultiLayer;
    P.X := PX(X);
    P.Y := PY(Y);
    P.Mode := ePadMode_Simple;
    P.TopShape := eRounded;
    P.TopXSize := MMsToCoord(2.2);
    P.TopYSize := MMsToCoord(2.2);
    P.HoleSize := MMsToCoord(2.2);
    P.Plated := False;
    P.Name := Name;
    Board.AddPCBObject(P);
    PCBServer.SendMessageToRobots(Board.I_ObjectAddress, c_Broadcast, PCBM_BoardRegisteration, P.I_ObjectAddress);
    { keeps copper out from under the screw head }
    K := PCBServer.PCBObjectFactory(eArcObject, eNoDimension, eCreate_Default);
    K.Layer := eKeepOutLayer;
    K.XCenter := PX(X);
    K.YCenter := PY(Y);
    K.Radius := MMsToCoord(2.2);
    K.LineWidth := MMsToCoord(0.2);
    K.StartAngle := 0;
    K.EndAngle := 360;
    Board.AddPCBObject(K);
    PCBServer.SendMessageToRobots(Board.I_ObjectAddress, c_Broadcast, PCBM_BoardRegisteration, K.I_ObjectAddress);
End;

{ takes out the four screw holes and their copper keep-out rings }
Procedure ClearHoles;
Var It : IPCB_BoardIterator; O : IPCB_Primitive; Old : TInterfaceList; I : Integer;
Begin
    Old := TInterfaceList.Create;
    It := Board.BoardIterator_Create;
    It.AddFilter_ObjectSet(MkSet(ePadObject, eArcObject));
    It.AddFilter_LayerSet(AllLayers);
    It.AddFilter_Method(eProcessAll);
    O := It.FirstPCBObject;
    While O <> Nil Do
    Begin
        If Not O.InComponent Then
        Begin
            If O.ObjectId = ePadObject Then
            Begin
                If Copy(O.Name, 1, 2) = 'MH' Then Old.Add(O);
            End
            Else If O.Layer = eKeepOutLayer Then Old.Add(O);
        End;
        O := It.NextPCBObject;
    End;
    Board.BoardIterator_Destroy(It);
    For I := 0 To Old.Count - 1 Do Board.RemovePCBObject(Old.Items[I]);
    Note('old holes and rings removed ' + IntToStr(Old.Count));
End;

{ the DMMS test pad is 1.0 mm; these are 1.5 mm }
Procedure TestPads;
Var It : IPCB_GroupIterator; P : IPCB_Pad; C : IPCB_Component; I, N : Integer;
Begin
    N := 0;
    For I := 1 To 14 Do
    Begin
        C := Nil;
        If (I = 5) Or (I = 7) Or (I >= 10) Then C := FindPart('TP' + IntToStr(I));
        If C <> Nil Then
        Begin
            It := C.GroupIterator_Create;
            It.AddFilter_ObjectSet(MkSet(ePadObject));
            P := It.FirstPCBObject;
            While P <> Nil Do
            Begin
                PCBServer.SendMessageToRobots(P.I_ObjectAddress, c_Broadcast, PCBM_BeginModify, c_NoEventData);
                P.TopXSize := MMsToCoord(1.5);
                P.TopYSize := MMsToCoord(1.5);
                PCBServer.SendMessageToRobots(P.I_ObjectAddress, c_Broadcast, PCBM_EndModify, c_NoEventData);
                N := N + 1;
                P := It.NextPCBObject;
            End;
            C.GroupIterator_Destroy(It);
        End;
    End;
    Note('test pads set to 1.5 mm: ' + IntToStr(N));
End;

{ the wider trace rule applies to this group of nets }
Procedure PowerClass;
Var It : IPCB_BoardIterator; C, Old : IPCB_ObjectClass; Found : Boolean; L : TStringList; I : Integer;
Begin
    Found := False;
    It := Board.BoardIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eClassObject));
    It.AddFilter_LayerSet(AllLayers);
    It.AddFilter_Method(eProcessAll);
    C := It.FirstPCBObject;
    While C <> Nil Do
    Begin
        If C.Name = 'POWER' Then
        Begin
            Found := True;
            Old := C;
        End;
        C := It.NextPCBObject;
    End;
    Board.BoardIterator_Destroy(It);
    { made again each time, so new nets get in }
    If Found Then Board.RemovePCBObject(Old);
    L := TStringList.Create;
    L.CommaText := 'GND,+3V3,+3V3A,3V3_PMU,VSYS,VBAT,BAT_IN,BAT_F,BAT_P,VBUS,VMID,VSCR,RECT,AC1,AC2,COIL_A,SW_A,SW_B,PMU_SW,PMU_L,PMU_LX,SPK_OUTP,SPK_OUTN,HAP_P,HAP_N';
    C := PCBServer.PCBClassFactoryByClassMember(eClassMemberKind_Net);
    C.SuperClass := False;
    C.Name := 'POWER';
    For I := 0 To L.Count - 1 Do C.AddMemberByName(L[I]);
    Board.AddPCBObject(C);
    PCBServer.SendMessageToRobots(Board.I_ObjectAddress, c_Broadcast, PCBM_BoardRegisteration, C.I_ObjectAddress);
    Note('POWER class made, nets: ' + IntToStr(L.Count));
End;

{ limits any cheap 4-layer service can make }

Procedure PartsA;
Begin
    PutPart('C1', 38.529, 20.796, 0, 0);
    PutPart('C10', 41.300, 14.600, 90, 0);
    PutPart('C11', 24.975, 21.400, 0, 0);
    PutPart('C12', 24.975, 22.600, 0, 0);
    PutPart('C13', 24.975, 23.800, 0, 0);
    PutPart('C14', 6.800, 25.000, 90, 0);
    PutPart('C15', 10.400, 19.650, 0, 0);
    PutPart('C16', 5.600, 22.200, 270, 0);
    PutPart('C17', 10.850, 27.000, 180, 0);
    PutPart('C18', 3.700, 22.700, 180, 0);
    PutPart('C2', 28.747, 24.693, 90, 0);
    PutPart('C21', 37.900, 28.400, 270, 0);
    PutPart('C22', 36.700, 28.400, 270, 0);
    PutPart('C23', 37.300, 25.100, 0, 0);
    PutPart('C24', 41.350, 23.100, 270, 0);
    PutPart('C25', 29.947, 24.693, 90, 0);
    PutPart('C26', 27.875, 28.350, 0, 0);
    PutPart('C27', 27.875, 33.150, 0, 0);
    PutPart('C28', 27.875, 34.800, 0, 0);
    PutPart('C29', 4.753, 36.119, 0, 0);
    PutPart('C3', 38.529, 19.596, 0, 0);
    PutPart('C30', 11.377, 37.069, 0, 0);
    PutPart('C31', 7.443, 36.119, 180, 0);
    PutPart('C32', 19.111, 35.173, 0, 0);
    PutPart('C33', 7.443, 32.519, 180, 0);
    PutPart('C34', 19.111, 32.773, 0, 0);
    PutPart('C35', 7.443, 33.719, 180, 0);
    PutPart('C36', 19.111, 33.973, 0, 0);
    PutPart('C37', 15.858, 36.323, 90, 0);
    PutPart('C38', 14.208, 36.323, 90, 0);
    PutPart('C39', 17.308, 36.227, 90, 0);
    PutPart('C4', 38.026, 14.657, 270, 0);
    PutPart('C40', 7.093, 31.069, 180, 0);
    PutPart('C41', 7.443, 34.919, 180, 0);
    PutPart('C42', 4.753, 34.919, 0, 0);
    PutPart('C43', 11.377, 38.269, 0, 0);
    PutPart('C44', 4.753, 33.719, 0, 0);
    PutPart('C45', 24.025, 39.400, 180, 0);
    PutPart('C46', 24.025, 38.200, 180, 0);
    PutPart('C47', 24.025, 37.000, 180, 0);
    PutPart('C48', 8.950, 27.650, 90, 0);
    PutPart('C49', 29.950, 43.200, 90, 0);
    PutPart('C5', 38.529, 18.396, 0, 0);
    PutPart('C50', 16.050, 22.650, 180, 0);
    PutPart('C51', 5.300, 25.000, 90, 0);
    PutPart('C52', 7.500, 28.000, 90, 0);
    PutPart('C6', 25.950, 15.650, 90, 0);
    PutPart('C7', 37.350, 8.100, 180, 0);
    PutPart('C8', 35.867, 12.498, 0, 0);
    PutPart('C9', 27.547, 24.693, 90, 0);
    PutPart('D10', 39.882, 32.079, 90, 0);
    PutPart('D8', 20.900, 4.750, 0, 0);
    PutPart('D9', 11.300, 17.950, 0, 0);
    PutPart('F1', 1.800, 10.150, 90, 0);
    PutPart('FB1', 38.788, 22.785, 180, 0);
    PutPart('J10', 2.200, 36.800, 0, 1);
    PutPart('J11', 2.200, 33.600, 0, 1);
    PutPart('J12', 2.200, 20.800, 0, 1);
    PutPart('J13', 2.200, 17.600, 0, 1);
    PutPart('J3', 43.100, 33.000, 0, 1);
End;

Procedure PartsB;
Begin
    PutPart('J4', 43.100, 36.100, 0, 1);
    PutPart('J5', 43.100, 20.600, 0, 1);
    PutPart('J6', 43.100, 23.700, 0, 1);
    PutPart('J7', 31.100, 37.600, 0, 0);
    PutPart('J8', 43.100, 26.800, 0, 1);
    PutPart('J9', 43.100, 29.900, 0, 1);
    PutPart('JP1', 2.200, 26.900, 90, 1);
    PutPart('L1', 24.350, 30.750, 90, 0);
    PutPart('L2', 15.750, 25.800, 0, 0);
    PutPart('L3', 6.850, 18.000, 0, 0);
    PutPart('P2', 4.500, 10.900, 180, 1);
    PutPart('Q2', 37.080, 31.783, 270, 0);
    PutPart('Q4', 4.500, 12.950, 270, 0);
    PutPart('R10', 24.310, 17.451, 0, 0);
    PutPart('R11', 6.750, 13.300, 90, 0);
    PutPart('R18', 4.000, 18.750, 270, 0);
    PutPart('R19', 6.800, 22.400, 90, 0);
    PutPart('R2', 32.438, 12.117, 270, 0);
    PutPart('R20', 12.000, 5.600, 0, 0);
    PutPart('R22', 24.100, 4.750, 0, 0);
    PutPart('R23', 19.200, 25.800, 0, 0);
    PutPart('R24', 20.100, 23.150, 180, 0);
    PutPart('R25', 20.100, 21.950, 180, 0);
    PutPart('R26', 35.450, 27.200, 270, 0);
    PutPart('R27', 41.533, 31.190, 90, 0);
    PutPart('R28', 21.500, 39.400, 180, 0);
    PutPart('R29', 21.500, 38.200, 180, 0);
    PutPart('R30', 30.100, 26.900, 180, 0);
    PutPart('R31', 30.100, 31.300, 0, 0);
    PutPart('R32', 30.100, 30.200, 180, 0);
    PutPart('R33', 15.276, 32.512, 0, 0);
    PutPart('R34', 15.276, 29.212, 180, 0);
    PutPart('R35', 15.276, 31.412, 180, 0);
    PutPart('R36', 15.276, 30.312, 180, 0);
    PutPart('R37', 21.500, 37.000, 180, 0);
    PutPart('R38', 21.500, 35.800, 0, 0);
    PutPart('R39', 24.000, 35.800, 180, 0);
    PutPart('R5', 24.310, 20.245, 0, 0);
    PutPart('R7', 38.080, 34.683, 90, 0);
    PutPart('R8', 36.980, 34.683, 270, 0);
    PutPart('R9', 24.310, 18.848, 0, 0);
    PutPart('SW1', 24.850, 2.000, 0, 0);
    PutPart('SW2', 20.150, 2.000, 0, 0);
    PutPart('SW3', 10.800, 43.600, 180, 0);
    PutPart('SW4', 22.500, 43.600, 180, 0);
    PutPart('SW5', 34.200, 43.600, 180, 0);
    PutPart('TP10', 43.400, 7.200, 0, 0);
    PutPart('TP11', 43.400, 9.740, 0, 0);
    PutPart('TP12', 43.400, 12.280, 0, 0);
    PutPart('TP13', 43.400, 14.820, 0, 0);
    PutPart('TP14', 43.400, 17.360, 0, 0);
    PutPart('TP5', 33.400, 30.600, 0, 0);
    PutPart('TP7', 17.600, 40.000, 0, 0);
    PutPart('U1', 31.697, 18.496, 180, 0);
    PutPart('U10', 27.600, 30.750, 180, 0);
    PutPart('U2', 40.300, 10.200, 90, 0);
    PutPart('U4', 22.500, 22.500, 0, 0);
    PutPart('U5', 10.450, 23.300, 90, 0);
    PutPart('U8', 40.200, 27.100, 90, 0);
    PutPart('U9', 11.372, 33.719, 0, 0);
End;

{ the drawing on the back, as silkscreen lines read from FaceSilk.txt.
  Loose lines already on that layer are cleared first, so it can run again. }
Procedure Drawing;
Var It : IPCB_BoardIterator; T : IPCB_Track; Old : TInterfaceList; F : TStringList; I, P : Integer; S : String; V : Array[0..2] Of Double; K : Integer;
Begin
    Old := TInterfaceList.Create;
    It := Board.BoardIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eTrackObject));
    It.AddFilter_LayerSet(MkSet(eBottomOverlay));
    It.AddFilter_Method(eProcessAll);
    T := It.FirstPCBObject;
    While T <> Nil Do
    Begin
        If Not T.InComponent Then Old.Add(T);
        T := It.NextPCBObject;
    End;
    Board.BoardIterator_Destroy(It);
    For I := 0 To Old.Count - 1 Do Board.RemovePCBObject(Old.Items[I]);
    F := TStringList.Create;
    F.LoadFromFile(Base + 'scripts\FaceSilk.txt');
    For I := 0 To F.Count - 1 Do
    Begin
        S := F[I];
        For K := 0 To 2 Do
        Begin
            P := Pos(' ', S);
            If P = 0 Then P := Length(S) + 1;
            V[K] := StrToFloat(Copy(S, 1, P - 1));
            S := Copy(S, P + 1, Length(S));
        End;
        T := PCBServer.PCBObjectFactory(eTrackObject, eNoDimension, eCreate_Default);
        T.Layer := eBottomOverlay;
        T.X1 := PX(V[0]); T.Y1 := PY(V[2]);
        T.X2 := PX(V[1]); T.Y2 := PY(V[2]);
        T.Width := MMsToCoord(0.15);
        Board.AddPCBObject(T);
        PCBServer.SendMessageToRobots(Board.I_ObjectAddress, c_Broadcast, PCBM_BoardRegisteration, T.I_ObjectAddress);
    End;
    Note('drawing lines ' + IntToStr(F.Count) + ', cleared ' + IntToStr(Old.Count));
End;

{ John's own traces, moved with their parts; charging ones are wider }
Procedure Trace(NetName : String; X1, Y1, X2, Y2, Wide : Double; Lay : TLayer);
Var T : IPCB_Track; It : IPCB_BoardIterator; N, Hit : IPCB_Net;
Begin
    Hit := Nil;
    It := Board.BoardIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eNetObject));
    It.AddFilter_LayerSet(AllLayers);
    It.AddFilter_Method(eProcessAll);
    N := It.FirstPCBObject;
    While N <> Nil Do
    Begin
        If N.Name = NetName Then Hit := N;
        N := It.NextPCBObject;
    End;
    Board.BoardIterator_Destroy(It);
    T := PCBServer.PCBObjectFactory(eTrackObject, eNoDimension, eCreate_Default);
    T.Layer := Lay;
    T.X1 := PX(X1); T.Y1 := PY(Y1);
    T.X2 := PX(X2); T.Y2 := PY(Y2);
    T.Width := MMsToCoord(Wide);
    If Hit = Nil Then Note('FAILED net ' + NetName) Else T.Net := Hit;
    Board.AddPCBObject(T);
    PCBServer.SendMessageToRobots(Board.I_ObjectAddress, c_Broadcast, PCBM_BoardRegisteration, T.I_ObjectAddress);
End;

Procedure ViaAt(NetName : String; X, Y, Wide, Hole : Double);
Var V : IPCB_Via; It : IPCB_BoardIterator; N : IPCB_Net;
Begin
    V := PCBServer.PCBObjectFactory(eViaObject, eNoDimension, eCreate_Default);
    V.X := PX(X); V.Y := PY(Y);
    V.Size := MMsToCoord(Wide);
    V.HoleSize := MMsToCoord(Hole);
    V.LowLayer := eTopLayer;
    V.HighLayer := eBottomLayer;
    It := Board.BoardIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eNetObject));
    It.AddFilter_LayerSet(AllLayers);
    It.AddFilter_Method(eProcessAll);
    N := It.FirstPCBObject;
    While N <> Nil Do
    Begin
        If N.Name = NetName Then V.Net := N;
        N := It.NextPCBObject;
    End;
    Board.BoardIterator_Destroy(It);
    Board.AddPCBObject(V);
    PCBServer.SendMessageToRobots(Board.I_ObjectAddress, c_Broadcast, PCBM_BoardRegisteration, V.I_ObjectAddress);
End;

{ keeps the AXP2101's pin 1 dot and outline clear of its neighbours }
Procedure ChipMarks;
Var It : IPCB_GroupIterator; O : IPCB_Primitive; C : IPCB_Component; CX, CY, R : TCoord;
Begin
    C := FindPart('U5');
    If C = Nil Then Exit;
    CX := C.X; CY := C.Y; R := MMsToCoord(2.95);
    It := C.GroupIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eArcObject, eTrackObject));
    O := It.FirstPCBObject;
    While O <> Nil Do
    Begin
        PCBServer.SendMessageToRobots(O.I_ObjectAddress, c_Broadcast, PCBM_BeginModify, c_NoEventData);
        If O.ObjectId = eArcObject Then
        Begin
            { the part is turned 90 degrees on the board }
            O.XCenter := CX - MMsToCoord(2.3);
            O.YCenter := CY - MMsToCoord(2.65);
        End
        Else If O.Layer = eMechanical15 Then
        Begin
            If O.X1 > CX Then O.X1 := CX + R Else O.X1 := CX - R;
            If O.X2 > CX Then O.X2 := CX + R Else O.X2 := CX - R;
            If O.Y1 > CY Then O.Y1 := CY + R Else O.Y1 := CY - R;
            If O.Y2 > CY Then O.Y2 := CY + R Else O.Y2 := CY - R;
        End;
        PCBServer.SendMessageToRobots(O.I_ObjectAddress, c_Broadcast, PCBM_EndModify, c_NoEventData);
        O := It.NextPCBObject;
    End;
    C.GroupIterator_Destroy(It);
    Note('chip marks tidied');
End;

Procedure ClearTraces;
Var It : IPCB_BoardIterator; T : IPCB_Track; Old : TInterfaceList; I : Integer;
Begin
    Old := TInterfaceList.Create;
    It := Board.BoardIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eTrackObject, eViaObject));
    It.AddFilter_LayerSet(MkSet(eTopLayer, eBottomLayer, eMultiLayer));
    It.AddFilter_Method(eProcessAll);
    T := It.FirstPCBObject;
    While T <> Nil Do
    Begin
        If Not T.InComponent Then Old.Add(T);
        T := It.NextPCBObject;
    End;
    Board.BoardIterator_Destroy(It);
    For I := 0 To Old.Count - 1 Do Board.RemovePCBObject(Old.Items[I]);
    Note('traces lifted ' + IntToStr(Old.Count));
End;

Procedure Traces;
Begin
    Trace('PMU_IRQ', 25.010, 17.451, 25.010, 17.551, 0.20, eTopLayer);
    Trace('PMU_IRQ', 25.010, 17.551, 25.705, 18.246, 0.20, eTopLayer);
    Trace('PMU_IRQ', 25.705, 18.246, 27.447, 18.246, 0.20, eTopLayer);
    Trace('BTN_2', 26.182, 18.746, 27.447, 18.746, 0.20, eTopLayer);
    Trace('BTN_2', 26.080, 18.848, 26.182, 18.746, 0.20, eTopLayer);
    Trace('BTN_2', 25.010, 18.848, 26.080, 18.848, 0.20, eTopLayer);
    Trace('BTN_1', 25.010, 20.145, 25.010, 20.245, 0.20, eTopLayer);
    Trace('BTN_1', 25.010, 20.145, 25.909, 19.246, 0.20, eTopLayer);
    Trace('BTN_1', 25.909, 19.246, 27.447, 19.246, 0.20, eTopLayer);
    Trace('AC2', 16.662, 36.273, 16.708, 36.227, 0.20, eTopLayer);
    Trace('AC2', 16.708, 36.227, 18.782, 36.227, 0.20, eTopLayer);
    Trace('AC2', 18.782, 36.227, 19.786, 35.223, 0.30, eTopLayer);
    Trace('AC2', 13.404, 36.273, 16.662, 36.273, 0.20, eTopLayer);
    Trace('RECT', 15.962, 35.552, 17.308, 35.552, 0.60, eTopLayer);
    Trace('RECT', 15.858, 35.448, 15.962, 35.552, 0.60, eTopLayer);
    Trace('AC2', 13.022, 35.469, 13.022, 35.891, 0.40, eTopLayer);
    Trace('AC2', 13.022, 35.891, 13.404, 36.273, 0.20, eTopLayer);
    Trace('AC2', 19.786, 35.173, 19.786, 35.223, 0.60, eTopLayer);
    Trace('AC2', 13.022, 35.891, 13.022, 36.049, 0.60, eTopLayer);
    Trace('FOD', 14.576, 32.512, 14.576, 32.612, 0.20, eTopLayer);
    Trace('FOD', 14.326, 32.862, 14.576, 32.612, 0.20, eTopLayer);
    Trace('FOD', 14.226, 32.862, 14.326, 32.862, 0.20, eTopLayer);
    Trace('FOD', 14.139, 32.949, 14.226, 32.862, 0.20, eTopLayer);
    Trace('FOD', 13.222, 32.949, 14.139, 32.949, 0.20, eTopLayer);
    Trace('FOD', 14.576, 32.512, 14.576, 32.512, 0.20, eTopLayer);
    Trace('FOD', 13.022, 32.969, 13.202, 32.969, 0.20, eTopLayer);
    Trace('FOD', 13.202, 32.969, 13.222, 32.949, 0.20, eTopLayer);
    Trace('QI_TS', 13.769, 30.895, 13.769, 32.031, 0.20, eTopLayer);
    Trace('QI_TS', 14.576, 30.312, 14.576, 30.362, 0.20, eTopLayer);
    Trace('QI_TS', 14.326, 30.612, 14.576, 30.362, 0.20, eTopLayer);
    Trace('QI_TS', 14.052, 30.612, 14.326, 30.612, 0.20, eTopLayer);
    Trace('QI_TS', 13.769, 30.895, 14.052, 30.612, 0.20, eTopLayer);
    Trace('COM2', 16.910, 33.469, 17.302, 33.077, 0.20, eTopLayer);
    Trace('COM2', 13.022, 33.469, 16.910, 33.469, 0.20, eTopLayer);
    Trace('BOOT2', 16.972, 34.469, 17.301, 34.798, 0.20, eTopLayer);
    Trace('BOOT2', 13.022, 34.469, 16.972, 34.469, 0.20, eTopLayer);
    Trace('VBUS', 7.443, 34.298, 7.589, 34.444, 0.20, eTopLayer);
    Trace('VBUS', 7.443, 31.719, 7.443, 34.298, 0.20, eTopLayer);
    Trace('VBUS', 7.589, 34.444, 7.693, 34.444, 0.20, eTopLayer);
    Trace('VBUS', 7.443, 31.719, 7.968, 31.194, 0.50, eTopLayer);
    Trace('VBUS', 7.693, 34.444, 8.118, 34.869, 0.20, eTopLayer);
    Trace('+3V3', 35.947, 15.746, 36.391, 15.746, 0.30, eTopLayer);
    Trace('+3V3', 36.391, 15.746, 36.805, 15.332, 0.30, eTopLayer);
    Trace('+3V3', 36.805, 15.332, 38.026, 15.332, 0.60, eTopLayer);
    Trace('+3V3', 34.499, 13.699, 34.867, 13.331, 0.40, eTopLayer);
    Trace('+3V3', 34.867, 12.823, 34.867, 13.331, 0.60, eTopLayer);
    Trace('+3V3', 34.867, 12.823, 35.192, 12.498, 0.60, eTopLayer);
    Trace('+3V3', 34.499, 13.699, 34.499, 14.194, 0.40, eTopLayer);
    Trace('+3V3', 34.447, 14.246, 34.499, 14.194, 0.30, eTopLayer);
    Trace('BOOT0', 32.447, 12.803, 32.447, 14.246, 0.20, eTopLayer);
    Trace('BOOT0', 32.438, 12.794, 32.447, 12.803, 0.20, eTopLayer);
    Trace('BUZZ_G', 36.980, 33.983, 36.980, 33.983, 0.20, eTopLayer);
    Trace('BUZZ_G', 36.980, 33.983, 38.080, 33.983, 0.20, eTopLayer);
    Trace('BUZZ_G', 38.030, 33.933, 38.080, 33.983, 0.20, eTopLayer);
    Trace('BUZZ_G', 38.030, 32.983, 38.030, 33.933, 0.20, eTopLayer);
    Trace('BUZZ_N', 37.080, 30.583, 37.173, 30.490, 0.20, eTopLayer);
    Trace('BUZZ_N', 37.173, 30.490, 41.533, 30.490, 0.20, eTopLayer);
    Trace('VBUS', 7.968, 31.069, 7.968, 31.194, 0.60, eTopLayer);
    Trace('VBUS', 8.118, 34.869, 8.118, 34.919, 0.60, eTopLayer);
    Trace('CLAMP1', 8.118, 33.719, 8.368, 33.969, 0.20, eTopLayer);
    Trace('CLAMP1', 8.368, 33.969, 9.722, 33.969, 0.20, eTopLayer);
    Trace('FOD', 14.576, 31.312, 14.826, 31.062, 0.20, eTopLayer);
    Trace('FOD', 14.826, 31.062, 14.980, 31.062, 0.20, eTopLayer);
    Trace('FOD', 14.576, 31.312, 14.576, 32.512, 0.20, eTopLayer);
    Trace('FOD', 15.326, 29.329, 15.326, 30.716, 0.20, eTopLayer);
    Trace('FOD', 15.326, 29.329, 15.443, 29.212, 0.20, eTopLayer);
    Trace('FOD', 15.443, 29.212, 15.976, 29.212, 0.20, eTopLayer);
    Trace('FOD', 14.980, 31.062, 15.326, 30.716, 0.20, eTopLayer);
    Trace('CLAMP2', 18.432, 33.969, 18.436, 33.973, 0.20, eTopLayer);
    Trace('CLAMP2', 13.022, 33.969, 18.432, 33.969, 0.20, eTopLayer);
    Trace('COM2', 17.302, 33.077, 18.132, 33.077, 0.20, eTopLayer);
    Trace('COM2', 18.132, 33.077, 18.436, 32.773, 0.20, eTopLayer);
    Trace('AC1', 10.702, 37.019, 10.702, 37.069, 0.60, eTopLayer);
    Trace('AC1', 9.722, 36.039, 10.702, 37.019, 0.50, eTopLayer);
    Trace('AC1', 9.722, 35.469, 9.722, 36.039, 0.40, eTopLayer);
    Trace('AC1', 10.702, 37.069, 10.702, 38.269, 0.60, eTopLayer);
    Trace('AC1', 6.768, 36.119, 6.768, 36.169, 0.60, eTopLayer);
    Trace('AC1', 6.768, 36.169, 7.443, 36.844, 0.30, eTopLayer);
    Trace('AC1', 7.443, 36.844, 8.901, 36.844, 0.20, eTopLayer);
    Trace('AC1', 8.901, 36.844, 9.722, 36.023, 0.50, eTopLayer);
    Trace('AC1', 5.428, 34.919, 5.682, 34.665, 0.60, eTopLayer);
    Trace('AC1', 5.682, 33.973, 5.682, 34.665, 0.60, eTopLayer);
    Trace('AC1', 5.428, 33.719, 5.682, 33.973, 0.60, eTopLayer);
    Trace('AC1', 6.768, 33.719, 7.022, 33.465, 0.30, eTopLayer);
    Trace('AC1', 7.022, 32.773, 7.022, 33.465, 0.30, eTopLayer);
    Trace('AC1', 6.768, 32.519, 7.022, 32.773, 0.30, eTopLayer);
    Trace('AC1', 5.428, 33.719, 6.768, 33.719, 0.60, eTopLayer);
    Trace('AC1', 5.682, 36.119, 6.768, 36.119, 0.60, eTopLayer);
    Trace('AC1', 5.428, 36.119, 5.682, 36.119, 0.60, eTopLayer);
    Trace('AC1', 5.428, 33.719, 5.682, 33.973, 0.60, eTopLayer);
    Trace('AC1', 5.682, 35.173, 5.682, 36.119, 0.60, eTopLayer);
    Trace('AC1', 5.428, 34.919, 5.682, 35.173, 0.60, eTopLayer);
    Trace('ILIM', 13.022, 30.499, 14.043, 29.478, 0.20, eTopLayer);
    Trace('ILIM', 14.576, 29.212, 14.576, 29.228, 0.20, eTopLayer);
    Trace('ILIM', 14.326, 29.478, 14.576, 29.228, 0.20, eTopLayer);
    Trace('ILIM', 14.043, 29.478, 14.326, 29.478, 0.20, eTopLayer);
    Trace('ILIM', 13.022, 30.499, 13.022, 31.969, 0.20, eTopLayer);
    Trace('BOOT2', 18.436, 35.123, 18.436, 35.173, 0.20, eTopLayer);
    Trace('BOOT2', 18.111, 34.798, 18.436, 35.123, 0.20, eTopLayer);
    Trace('BOOT2', 17.301, 34.798, 18.111, 34.798, 0.20, eTopLayer);
    Trace('AC2', 12.052, 37.019, 13.022, 36.049, 0.60, eTopLayer);
    Trace('AC2', 12.052, 37.069, 12.052, 38.269, 0.60, eTopLayer);
    Trace('AC2', 19.461, 34.298, 19.786, 33.973, 0.60, eTopLayer);
    Trace('AC2', 19.461, 34.298, 19.461, 34.848, 0.60, eTopLayer);
    Trace('AC2', 19.461, 34.848, 19.786, 35.173, 0.60, eTopLayer);
    Trace('AC2', 19.461, 33.098, 19.786, 32.773, 0.60, eTopLayer);
    Trace('AC2', 19.461, 33.098, 19.461, 33.648, 0.60, eTopLayer);
    Trace('AC2', 19.461, 33.648, 19.786, 33.973, 0.60, eTopLayer);
    Trace('BOOT1', 9.702, 34.989, 9.722, 34.969, 0.20, eTopLayer);
    Trace('BOOT1', 9.458, 34.989, 9.702, 34.989, 0.20, eTopLayer);
    Trace('BOOT1', 9.124, 35.323, 9.458, 34.989, 0.18, eTopLayer);
    Trace('BOOT1', 9.124, 35.323, 9.124, 35.420, 0.20, eTopLayer);
    Trace('BOOT1', 8.901, 35.644, 9.124, 35.420, 0.20, eTopLayer);
    Trace('BOOT1', 8.797, 35.644, 8.901, 35.644, 0.20, eTopLayer);
    Trace('BOOT1', 8.372, 36.069, 8.797, 35.644, 0.20, eTopLayer);
    Trace('BOOT1', 8.168, 36.069, 8.372, 36.069, 0.20, eTopLayer);
    Trace('BOOT1', 8.118, 36.119, 8.168, 36.069, 0.20, eTopLayer);
    Trace('COM1', 8.903, 32.894, 9.348, 33.339, 0.20, eTopLayer);
    Trace('COM1', 9.348, 33.339, 9.412, 33.339, 0.20, eTopLayer);
    Trace('COM1', 9.412, 33.339, 9.542, 33.469, 0.20, eTopLayer);
    Trace('COM1', 9.542, 33.469, 9.722, 33.469, 0.20, eTopLayer);
    Trace('COM1', 8.118, 32.519, 8.118, 32.569, 0.20, eTopLayer);
    Trace('COM1', 8.118, 32.569, 8.443, 32.894, 0.20, eTopLayer);
    Trace('COM1', 8.443, 32.894, 8.903, 32.894, 0.20, eTopLayer);
    Trace('QI_TS', 13.042, 32.449, 13.351, 32.449, 0.20, eTopLayer);
    Trace('QI_TS', 13.022, 32.469, 13.042, 32.449, 0.20, eTopLayer);
    Trace('QI_TS', 13.351, 32.449, 13.769, 32.031, 0.20, eTopLayer);
    Trace('RECT', 13.022, 34.969, 13.042, 34.989, 0.20, eTopLayer);
    Trace('RECT', 13.410, 34.989, 13.869, 35.448, 0.30, eTopLayer);
    Trace('RECT', 13.042, 34.989, 13.410, 34.989, 0.20, eTopLayer);
    Trace('RECT', 13.869, 35.448, 15.858, 35.448, 0.60, eTopLayer);
    Trace('VBUS', 8.772, 34.469, 9.722, 34.469, 0.30, eTopLayer);
    Trace('VBUS', 8.372, 34.869, 8.772, 34.469, 0.30, eTopLayer);
    Trace('VBUS', 8.168, 34.869, 8.372, 34.869, 0.60, eTopLayer);
    Trace('VBUS', 8.118, 34.919, 8.168, 34.869, 0.60, eTopLayer);
    Trace('COIL_A', 4.078, 33.719, 4.332, 33.973, 0.60, eTopLayer);
    Trace('COIL_A', 3.978, 35.019, 4.078, 34.919, 0.60, eTopLayer);
    Trace('COIL_A', 4.078, 34.919, 4.332, 34.665, 0.60, eTopLayer);
    Trace('COIL_A', 4.078, 34.919, 4.332, 35.173, 0.60, eTopLayer);
    Trace('COIL_A', 4.078, 36.119, 4.332, 35.865, 0.60, eTopLayer);
    Trace('COIL_A', 4.332, 33.973, 4.332, 34.665, 0.60, eTopLayer);
    Trace('COIL_A', 4.332, 35.173, 4.332, 35.865, 0.60, eTopLayer);
    Trace('VCI_EN_P', 22.200, 35.800, 22.200, 35.800, 0.20, eTopLayer);
    Trace('VCI_EN_P', 22.200, 35.800, 22.200, 37.000, 0.20, eTopLayer);
    Trace('TP_VDD', 24.700, 35.800, 24.700, 37.000, 0.20, eTopLayer);
    Trace('TP_VDD', 24.700, 35.800, 24.700, 35.800, 0.20, eTopLayer);
    Trace('RECT', 17.308, 33.844, 17.308, 35.552, 0.60, eBottomLayer);
    Trace('RECT', 15.976, 32.512, 17.308, 33.844, 0.60, eBottomLayer);
    ViaAt('RECT', 15.976, 32.512, 0.610, 0.300);
    ViaAt('RECT', 17.308, 35.552, 0.610, 0.300);
    Note('traces put back 148');
End;

Procedure PlaceBoard;
Begin
    { the board is routed now, and this would lift the traces }
    If FileExists(Base + 'scripts\WireBoard.log') Then
    Begin
        ShowMessage('John.PcbDoc is already routed. Use WireBoard instead.');
        Exit;
    End;
    LogLines := TStringList.Create;
    Client.ShowDocument(Client.OpenDocument('PCB', Base + 'John.PcbDoc'));
    Board := PCBServer.GetPCBBoardByPath(Base + 'John.PcbDoc');
    If Board = Nil Then
    Begin
        Note('FAILED: board not open');
        Exit;
    End;
    OX := MilsToCoord(2000);
    OY := MilsToCoord(2000);
    PCBServer.PreProcess;
    ClearTraces;
    PartsA;
    PartsB;
    Note('parts placed, back parts turned');
    Traces;
    ChipMarks;
    ClearHoles;
    Hole('MH1', 3.5, 3.5);
    Hole('MH2', 41.5, 3.5);
    Hole('MH3', 3.5, 41.5);
    Hole('MH4', 41.5, 41.5);
    Note('holes added');
    TestPads;
    PowerClass;
    Drawing;
    Outline;
    Board.XOrigin := OX;
    Board.YOrigin := OY;
    PCBServer.PostProcess;
    Board.ViewManager_FullUpdate;
    Client.SendMessage('PCB:Zoom', 'Action=Board', 255, Client.CurrentView);
    Note('all done');
End;
