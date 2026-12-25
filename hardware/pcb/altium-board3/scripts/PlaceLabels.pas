{ Desk Cube board 3: sets the size, angle and position of every part label.
 0.7 mm tall with a 0.15 mm line. Safe to run again. }
Const
    LabelBoard = 'C:\Users\John\Documents\GitHub\John STM\hardware\pcb\altium-board3\John.PcbDoc';
    LabelLog = 'C:\Users\John\Documents\GitHub\John STM\hardware\pcb\altium-board3\scripts\PlaceLabels.log';

Var
    LB : IPCB_Board;
    LT : TStringList;
    LDone : Integer;

{ cx, cy: middle of the label in mm from the bottom left corner of the board, seen from the front }
Procedure Lab(Des : String; cx, cy, ang, high, wide : Double);
Var It : IPCB_BoardIterator; C, H : IPCB_Component; R : TCoordRect; mx, my : TCoord;
Begin
    H := Nil;
    It := LB.BoardIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eComponentObject));
    It.AddFilter_LayerSet(AllLayers);
    It.AddFilter_Method(eProcessAll);
    C := It.FirstPCBObject;
    While C <> Nil Do
    Begin
        If C.Name.Text = Des Then H := C;
        C := It.NextPCBObject;
    End;
    LB.BoardIterator_Destroy(It);
    If H = Nil Then Begin LT.Add('missing ' + Des); Exit; End;
    PCBServer.SendMessageToRobots(H.I_ObjectAddress, c_Broadcast, PCBM_BeginModify, c_NoEventData);
    H.ChangeNameAutoposition(eAutoPos_Manual);
    PCBServer.SendMessageToRobots(H.Name.I_ObjectAddress, c_Broadcast, PCBM_BeginModify, c_NoEventData);
    H.Name.Size := MMsToCoord(high);
    H.Name.Width := MMsToCoord(wide);
    H.Name.Rotation := ang;
    R := H.Name.BoundingRectangle;
    mx := (R.Left + R.Right) Div 2;
    my := (R.Bottom + R.Top) Div 2;
    H.Name.MoveByXY(LB.XOrigin + MMsToCoord(cx) - mx, LB.YOrigin + MMsToCoord(cy) - my);
    PCBServer.SendMessageToRobots(H.Name.I_ObjectAddress, c_Broadcast, PCBM_EndModify, c_NoEventData);
    PCBServer.SendMessageToRobots(H.I_ObjectAddress, c_Broadcast, PCBM_EndModify, c_NoEventData);
    LDone := LDone + 1;
End;

Procedure Labels1;
Begin
    Lab('C1', 40.205, 18.475, 0, 0.7, 0.15);
    Lab('C10', 40.175, 14.620, 90, 0.7, 0.15);
    Lab('C11', 24.970, 20.275, 0, 0.7, 0.15);
    Lab('C12', 26.725, 22.620, 90, 0.7, 0.15);
    Lab('C13', 25.170, 25.075, 0, 0.7, 0.15);
    Lab('C14', 13.825, 26.170, 90, 0.7, 0.15);
    Lab('C15', 5.875, 18.920, 90, 0.7, 0.15);
    Lab('C16', 9.625, 26.420, 90, 0.7, 0.15);
    Lab('C17', 15.775, 14.320, 90, 0.7, 0.15);
    Lab('C18', 7.375, 24.120, 90, 0.7, 0.15);
    Lab('C2', 29.255, 24.275, 0, 0.7, 0.15);
    Lab('C21', 37.420, 26.625, 0, 0.7, 0.15);
    Lab('C22', 35.275, 29.420, 90, 0.7, 0.15);
    Lab('C23', 37.320, 23.675, 0, 0.7, 0.15);
    Lab('C24', 41.325, 20.820, 90, 0.7, 0.15);
    Lab('C25', 31.525, 22.520, 90, 0.7, 0.15);
    Lab('C26', 26.825, 28.670, 90, 0.7, 0.15);
    Lab('C27', 34.275, 26.020, 90, 0.7, 0.15);
    Lab('C28', 34.775, 31.670, 90, 0.7, 0.15);
    Lab('C29', 4.770, 37.275, 0, 0.7, 0.15);
    Lab('C3', 40.205, 17.375, 0, 0.7, 0.15);
    Lab('C30', 9.070, 37.325, 0, 0.7, 0.15);
    Lab('C31', 7.475, 38.870, 90, 0.7, 0.15);
    Lab('C32', 17.375, 34.020, 90, 0.7, 0.15);
    Lab('C33', 5.070, 31.475, 0, 0.7, 0.15);
    Lab('C34', 21.420, 32.425, 0, 0.7, 0.15);
    Lab('C35', 5.170, 32.575, 0, 0.7, 0.15);
    Lab('C36', 21.420, 33.625, 0, 0.7, 0.15);
    Lab('C37', 15.825, 39.220, 90, 0.7, 0.15);
    Lab('C38', 14.175, 39.220, 90, 0.7, 0.15);
    Lab('C39', 17.325, 38.870, 90, 0.7, 0.15);
    Lab('C4', 37.575, 14.505, 90, 0.7, 0.15);
    Lab('C40', 4.470, 29.675, 0, 0.7, 0.15);
    Lab('C41', 6.970, 37.275, 0, 0.7, 0.15);
    Lab('C42', 2.470, 34.975, 0, 0.7, 0.15);
    Lab('C43', 9.070, 38.525, 0, 0.7, 0.15);
    Lab('C44', 2.770, 32.175, 0, 0.7, 0.15);
    Lab('C45', 24.020, 40.530, 0, 0.7, 0.15);
    Lab('C46', 26.170, 40.530, 0, 0.7, 0.15);
    Lab('C47', 28.320, 40.530, 0, 0.7, 0.15);
    Lab('C48', 15.620, 18.625, 0, 0.7, 0.15);
    Lab('C49', 18.670, 20.875, 0, 0.7, 0.15);
    Lab('C5', 38.905, 14.975, 0, 0.7, 0.15);
    Lab('C50', 21.970, 13.175, 0, 0.7, 0.15);
    Lab('C51', 12.475, 26.770, 90, 0.7, 0.15);
End;

Procedure Labels2;
Begin
    Lab('C52', 21.375, 28.170, 90, 0.7, 0.15);
    Lab('C53', 9.770, 30.525, 0, 0.7, 0.15);
    Lab('C54', 14.970, 4.725, 0, 0.7, 0.15);
    Lab('C6', 25.625, 15.005, 90, 0.7, 0.15);
    Lab('C7', 35.355, 8.075, 0, 0.7, 0.15);
    Lab('C8', 37.555, 10.175, 0, 0.7, 0.15);
    Lab('C9', 27.925, 24.755, 90, 0.7, 0.15);
    Lab('D1', 23.325, 9.605, 90, 0.7, 0.15);
    Lab('D10', 39.875, 35.270, 90, 0.7, 0.15);
    Lab('D2', 22.225, 9.605, 90, 0.7, 0.15);
    Lab('D3', 18.205, 7.925, 0, 0.7, 0.15);
    Lab('D8', 33.100, 7.000, 90, 0.7, 0.15);
    Lab('D9', 4.125, 16.205, 90, 0.7, 0.15);
    Lab('F1', 7.655, 10.125, 0, 0.7, 0.15);
    Lab('FB1', 38.570, 21.825, 0, 0.7, 0.15);
    Lab('J1', 28.005, 4.025, 0, 0.7, 0.15);
    Lab('J10', 4.770, 36.775, 0, 0.7, 0.15);
    Lab('J11', 4.770, 33.575, 0, 0.7, 0.15);
    Lab('J12', 4.770, 17.575, 0, 0.7, 0.15);
    Lab('J13', 4.770, 20.775, 0, 0.7, 0.15);
    Lab('J3', 40.755, 32.975, 0, 0.7, 0.15);
    Lab('J4', 43.055, 38.175, 0, 0.7, 0.15);
    Lab('J5', 43.055, 18.575, 0, 0.7, 0.15);
    Lab('J6', 40.755, 23.675, 0, 0.7, 0.15);
    Lab('J7', 31.105, 35.375, 0, 0.7, 0.15);
    Lab('J8', 40.755, 26.775, 0, 0.7, 0.15);
    Lab('J9', 40.755, 29.875, 0, 0.7, 0.15);
    Lab('JP1', 4.770, 26.925, 0, 0.7, 0.15);
    Lab('L1', 27.325, 32.155, 90, 0.7, 0.15);
    Lab('L2', 21.875, 15.055, 90, 0.7, 0.15);
    Lab('L3', 16.975, 27.405, 90, 0.7, 0.15);
    Lab('P2', 4.555, 7.175, 0, 0.7, 0.15);
    Lab('Q1', 15.255, 10.775, 0, 0.7, 0.15);
    Lab('Q2', 35.555, 34.025, 0, 0.7, 0.15);
    Lab('Q3', 9.505, 6.425, 0, 0.7, 0.15);
    Lab('Q4', 3.555, 12.875, 0, 0.7, 0.15);
    Lab('R1', 19.875, 10.205, 90, 0.7, 0.15);
    Lab('R10', 5.170, 22.075, 0, 0.7, 0.15);
    Lab('R11', 5.875, 16.170, 90, 0.7, 0.15);
    Lab('R18', 18.625, 27.670, 90, 0.7, 0.15);
    Lab('R19', 10.875, 26.120, 90, 0.7, 0.15);
    Lab('R2', 30.625, 9.855, 90, 0.7, 0.15);
    Lab('R20', 12.920, 12.175, 0, 0.7, 0.15);
    Lab('R22', 29.575, 6.870, 90, 0.7, 0.15);
    Lab('R23', 21.770, 19.375, 0, 0.7, 0.15);
End;

Procedure Labels3;
Begin
    Lab('R24', 21.075, 25.020, 90, 0.7, 0.15);
    Lab('R25', 22.170, 20.475, 0, 0.7, 0.15);
    Lab('R26', 35.425, 24.970, 90, 0.7, 0.15);
    Lab('R27', 41.525, 33.420, 90, 0.7, 0.15);
    Lab('R28', 19.070, 39.375, 0, 0.7, 0.15);
    Lab('R29', 19.270, 38.175, 0, 0.7, 0.15);
    Lab('R3', 27.205, 7.975, 0, 0.7, 0.15);
    Lab('R30', 28.070, 26.225, 0, 0.7, 0.15);
    Lab('R31', 31.070, 24.325, 0, 0.7, 0.15);
    Lab('R32', 33.225, 25.870, 90, 0.7, 0.15);
    Lab('R33', 15.620, 33.625, 0, 0.7, 0.15);
    Lab('R34', 13.020, 29.225, 0, 0.7, 0.15);
    Lab('R35', 17.520, 31.425, 0, 0.7, 0.15);
    Lab('R36', 17.520, 30.325, 0, 0.7, 0.15);
    Lab('R37', 19.270, 36.975, 0, 0.7, 0.15);
    Lab('R38', 21.570, 34.675, 0, 0.7, 0.15);
    Lab('R39', 23.970, 34.675, 0, 0.7, 0.15);
    Lab('R4', 12.305, 10.625, 0, 0.7, 0.15);
    Lab('R5', 22.105, 17.975, 0, 0.7, 0.15);
    Lab('R7', 38.075, 36.555, 90, 0.7, 0.15);
    Lab('R8', 35.655, 35.075, 0, 0.7, 0.15);
    Lab('R9', 22.105, 16.575, 0, 0.7, 0.15);
    Lab('SW1', 38.520, 2.225, 0, 0.7, 0.15);
    Lab('SW2', 30.420, 4.025, 0, 0.7, 0.15);
    Lab('SW3', 34.220, 41.325, 0, 0.7, 0.15);
    Lab('SW4', 27.020, 43.225, 0, 0.7, 0.15);
    Lab('SW5', 10.820, 41.325, 0, 0.7, 0.15);
    Lab('TP10', 44.075, 4.885, 90, 0.7, 0.15);
    Lab('TP11', 42.080, 7.950, 90, 0.6, 0.1);
    Lab('TP12', 42.080, 12.280, 90, 0.6, 0.1);
    Lab('TP13', 41.135, 16.325, 0, 0.7, 0.15);
    Lab('TP14', 43.235, 18.775, 0, 0.7, 0.15);
    Lab('U1', 32.805, 21.725, 0, 0.7, 0.15);
    Lab('U10', 27.220, 30.825, 0, 0.7, 0.15);
    Lab('U2', 40.355, 6.675, 0, 0.7, 0.15);
    Lab('U4', 22.455, 24.525, 0, 0.7, 0.15);
    Lab('U5', 11.255, 21.725, 0, 0.7, 0.15);
    Lab('U8', 40.125, 23.555, 90, 0.7, 0.15);
    Lab('U9', 14.000, 33.841, 90, 0.7, 0.15);
End;

Procedure PlaceLabels;
Begin
    LT := TStringList.Create;
    LDone := 0;
    LB := PCBServer.GetPCBBoardByPath(LabelBoard);
    If LB = Nil Then
    Begin
        LT.Add('FAILED: board not open');
        LT.SaveToFile(LabelLog);
        Exit;
    End;
    LT.Add('origin ' + FloatToStr(CoordToMMs(LB.XOrigin)) + ' ' + FloatToStr(CoordToMMs(LB.YOrigin)));
    PCBServer.PreProcess;
    Labels1;
    Labels2;
    Labels3;
    PCBServer.PostProcess;
    LB.ViewManager_FullUpdate;
    LT.Add(IntToStr(LDone) + ' labels placed');
    LT.SaveToFile(LabelLog);
End;
