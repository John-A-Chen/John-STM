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
    Lab('C1', 40.455, 20.775, 0, 0.7, 0.15);
    Lab('C10', 40.175, 14.620, 90, 0.7, 0.15);
    Lab('C11', 24.950, 24.920, 0, 0.7, 0.15);
    Lab('C12', 24.950, 25.920, 0, 0.7, 0.15);
    Lab('C13', 24.950, 26.920, 0, 0.7, 0.15);
    Lab('C14', 16.870, 23.025, 0, 0.7, 0.15);
    Lab('C15', 6.625, 21.270, 90, 0.7, 0.15);
    Lab('C16', 9.370, 22.225, 0, 0.7, 0.15);
    Lab('C17', 15.775, 14.320, 90, 0.7, 0.15);
    Lab('C18', 8.425, 25.920, 90, 0.7, 0.15);
    Lab('C2', 28.125, 26.705, 90, 0.7, 0.15);
    Lab('C21', 37.420, 26.525, 0, 0.7, 0.15);
    Lab('C22', 35.020, 29.025, 0, 0.7, 0.15);
    Lab('C23', 35.020, 25.075, 0, 0.7, 0.15);
    Lab('C24', 41.725, 20.720, 90, 0.7, 0.15);
    Lab('C25', 31.025, 25.020, 90, 0.7, 0.15);
    Lab('C26', 30.520, 28.025, 0, 0.7, 0.15);
    Lab('C27', 30.520, 33.475, 0, 0.7, 0.15);
    Lab('C28', 25.775, 34.720, 90, 0.7, 0.15);
    Lab('C29', 4.770, 37.275, 0, 0.7, 0.15);
    Lab('C3', 40.455, 19.575, 0, 0.7, 0.15);
    Lab('C30', 9.625, 37.420, 90, 0.7, 0.15);
    Lab('C31', 7.440, 39.240, 0, 0.7, 0.15);
    Lab('C32', 19.020, 36.325, 0, 0.7, 0.15);
    Lab('C33', 5.170, 32.475, 0, 0.7, 0.15);
    Lab('C34', 19.275, 31.120, 90, 0.7, 0.15);
    Lab('C35', 7.440, 37.240, 0, 0.7, 0.15);
    Lab('C36', 21.420, 33.625, 0, 0.7, 0.15);
    Lab('C37', 15.825, 39.170, 90, 0.7, 0.15);
    Lab('C38', 14.175, 39.170, 90, 0.7, 0.15);
    Lab('C39', 17.386, 33.886, 90, 0.7, 0.15);
    Lab('C4', 38.025, 12.555, 90, 0.7, 0.15);
    Lab('C40', 4.270, 31.025, 0, 0.7, 0.15);
    Lab('C41', 7.440, 38.240, 0, 0.7, 0.15);
    Lab('C42', 2.470, 34.975, 0, 0.7, 0.15);
    Lab('C43', 11.370, 39.425, 0, 0.7, 0.15);
    Lab('C44', 2.770, 32.175, 0, 0.7, 0.15);
    Lab('C45', 24.020, 40.530, 0, 0.7, 0.15);
    Lab('C46', 26.170, 40.530, 0, 0.7, 0.15);
    Lab('C47', 28.320, 40.530, 0, 0.7, 0.15);
    Lab('C48', 17.020, 20.825, 0, 0.7, 0.15);
    Lab('C49', 29.925, 40.920, 90, 0.7, 0.15);
    Lab('C5', 40.455, 18.375, 0, 0.7, 0.15);
    Lab('C50', 21.970, 13.175, 0, 0.7, 0.15);
    Lab('C51', 11.470, 22.175, 0, 0.7, 0.15);
End;

Procedure Labels2;
Begin
    Lab('C52', 17.370, 25.825, 0, 0.7, 0.15);
    Lab('C53', 5.270, 29.325, 0, 0.7, 0.15);
    Lab('C54', 15.120, 3.125, 0, 0.7, 0.15);
    Lab('C6', 25.925, 13.555, 90, 0.7, 0.15);
    Lab('C7', 35.255, 8.075, 0, 0.7, 0.15);
    Lab('C8', 35.905, 11.375, 0, 0.7, 0.15);
    Lab('C9', 27.025, 26.705, 90, 0.7, 0.15);
    Lab('D1', 23.425, 9.605, 90, 0.7, 0.15);
    Lab('D10', 40.075, 35.370, 90, 0.7, 0.15);
    Lab('D2', 22.325, 9.605, 90, 0.7, 0.15);
    Lab('D3', 18.205, 7.925, 0, 0.7, 0.15);
    Lab('D8', 35.205, 6.175, 0, 0.7, 0.15);
    Lab('D9', 4.125, 16.205, 90, 0.7, 0.15);
    Lab('F1', 7.655, 10.125, 0, 0.7, 0.15);
    Lab('FB1', 36.070, 23.925, 0, 0.7, 0.15);
    Lab('J1', 28.005, 4.025, 0, 0.7, 0.15);
    Lab('J10', 4.770, 36.775, 0, 0.7, 0.15);
    Lab('J11', 4.770, 33.575, 0, 0.7, 0.15);
    Lab('J12', 4.770, 20.775, 0, 0.7, 0.15);
    Lab('J13', 4.770, 17.575, 0, 0.7, 0.15);
    Lab('J3', 40.755, 32.975, 0, 0.7, 0.15);
    Lab('J4', 43.055, 38.175, 0, 0.7, 0.15);
    Lab('J5', 42.955, 18.575, 0, 0.7, 0.15);
    Lab('J6', 40.755, 23.675, 0, 0.7, 0.15);
    Lab('J7', 31.105, 35.375, 0, 0.7, 0.15);
    Lab('J8', 40.755, 26.775, 0, 0.7, 0.15);
    Lab('J9', 40.755, 29.875, 0, 0.7, 0.15);
    Lab('JP1', 4.770, 26.925, 0, 0.7, 0.15);
    Lab('L1', 21.255, 30.725, 0, 0.7, 0.15);
    Lab('L2', 18.975, 19.655, 90, 0.7, 0.15);
    Lab('L3', 8.405, 27.725, 0, 0.7, 0.15);
    Lab('P2', 4.455, 9.675, 0, 0.7, 0.15);
    Lab('Q1', 15.355, 9.175, 0, 0.7, 0.15);
    Lab('Q2', 34.755, 33.025, 0, 0.7, 0.15);
    Lab('Q3', 9.355, 5.025, 0, 0.7, 0.15);
    Lab('Q4', 8.505, 12.875, 0, 0.7, 0.15);
    Lab('R1', 18.405, 9.875, 0, 0.7, 0.15);
    Lab('R10', 24.070, 16.375, 0, 0.7, 0.15);
    Lab('R11', 6.220, 16.625, 0, 0.7, 0.15);
    Lab('R18', 15.725, 26.620, 90, 0.7, 0.15);
    Lab('R19', 5.120, 23.975, 0, 0.7, 0.15);
    Lab('R2', 32.475, 10.255, 90, 0.7, 0.15);
    Lab('R20', 0.925, 12.070, 90, 0.7, 0.15);
    Lab('R22', 30.675, 9.220, 90, 0.7, 0.15);
    Lab('R23', 22.420, 14.375, 0, 0.7, 0.15);
End;

Procedure Labels3;
Begin
    Lab('R24', 19.970, 24.225, 0, 0.7, 0.15);
    Lab('R25', 17.770, 21.925, 0, 0.7, 0.15);
    Lab('R26', 34.225, 27.170, 90, 0.7, 0.15);
    Lab('R27', 41.525, 33.420, 90, 0.7, 0.15);
    Lab('R28', 21.470, 40.475, 0, 0.7, 0.15);
    Lab('R29', 19.675, 39.170, 90, 0.7, 0.15);
    Lab('R3', 27.305, 7.975, 0, 0.7, 0.15);
    Lab('R30', 32.470, 26.875, 0, 0.7, 0.15);
    Lab('R31', 32.670, 32.425, 0, 0.7, 0.15);
    Lab('R32', 30.770, 29.075, 0, 0.7, 0.15);
    Lab('R33', 15.591, 33.636, 0, 0.7, 0.15);
    Lab('R34', 17.520, 29.225, 0, 0.7, 0.15);
    Lab('R35', 17.620, 31.425, 0, 0.7, 0.15);
    Lab('R36', 17.620, 30.325, 0, 0.7, 0.15);
    Lab('R37', 19.270, 37.575, 0, 0.7, 0.15);
    Lab('R38', 21.470, 34.675, 0, 0.7, 0.15);
    Lab('R39', 23.970, 34.575, 0, 0.7, 0.15);
    Lab('R4', 12.125, 10.255, 90, 0.7, 0.15);
    Lab('R5', 22.155, 20.225, 0, 0.7, 0.15);
    Lab('R7', 38.075, 36.555, 90, 0.7, 0.15);
    Lab('R8', 35.875, 34.655, 90, 0.7, 0.15);
    Lab('R9', 22.355, 18.825, 0, 0.7, 0.15);
    Lab('SW1', 38.420, 2.225, 0, 0.7, 0.15);
    Lab('SW2', 30.420, 4.225, 0, 0.7, 0.15);
    Lab('SW3', 15.320, 43.025, 0, 0.7, 0.15);
    Lab('SW4', 27.020, 42.825, 0, 0.7, 0.15);
    Lab('SW5', 34.320, 41.325, 0, 0.7, 0.15);
    Lab('TP10', 44.075, 4.935, 90, 0.7, 0.15);
    Lab('TP11', 42.080, 7.950, 90, 0.6, 0.1);
    Lab('TP12', 42.080, 12.280, 90, 0.6, 0.1);
    Lab('TP13', 41.975, 17.185, 90, 0.7, 0.15);
    Lab('TP14', 43.235, 19.075, 0, 0.7, 0.15);
    Lab('TP5', 32.870, 29.225, 0, 0.7, 0.15);
    Lab('TP7', 17.570, 41.375, 0, 0.7, 0.15);
    Lab('U1', 32.355, 24.275, 0, 0.7, 0.15);
    Lab('U10', 30.520, 32.375, 0, 0.7, 0.15);
    Lab('U2', 40.355, 6.575, 0, 0.7, 0.15);
    Lab('U4', 22.455, 24.475, 0, 0.7, 0.15);
    Lab('U5', 11.255, 14.725, 0, 0.7, 0.15);
    Lab('U8', 42.705, 28.175, 0, 0.7, 0.15);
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
