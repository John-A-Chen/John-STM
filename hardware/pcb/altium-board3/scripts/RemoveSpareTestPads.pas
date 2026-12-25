{ Desk Cube board 3: takes the two spare test pads, TP5 and TP7, and their short wires
  off the Power B3 sheet. Run it after RedrawSheets, which still draws them. Safe to run again. }

Const
    TBase = 'C:\Users\John\Documents\GitHub\John STM\hardware\pcb\altium-board3\';

Var
    TS : ISch_Document;
    TT : TStringList;

Procedure TakeOffSheet(PadX : Integer);
Var It : ISch_Iterator; O : ISch_BasicContainer; L : TInterfaceList; I : Integer; X, Y : Integer; Hit : Boolean; P : TLocation;
Begin
    L := TInterfaceList.Create;
    It := TS.SchIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eSchComponent, eWire, eNetLabel, ePowerObject));
    O := It.FirstSchObject;
    While O <> Nil Do
    Begin
        Hit := False;
        If O.ObjectId = eWire Then
        Begin
            If O.VerticesCount = 2 Then
            Begin
                P := O.Vertex[1];
                X := CoordToMils(P.X) Div 10;
                Y := CoordToMils(P.Y) Div 10;
                P := O.Vertex[2];
                Hit := (X = PadX) And (CoordToMils(P.X) Div 10 = PadX) And (Y >= 160) And (Y <= 190) And (CoordToMils(P.Y) Div 10 >= 160) And (CoordToMils(P.Y) Div 10 <= 190);
            End;
        End
        Else
        Begin
            X := CoordToMils(O.Location.X) Div 10;
            Y := CoordToMils(O.Location.Y) Div 10;
            If O.ObjectId = eSchComponent Then
                Hit := (O.Designator.Text = 'TP5') Or (O.Designator.Text = 'TP7')
            Else
                Hit := (X = PadX) And (Y = 160);
        End;
        If Hit Then L.Add(O);
        O := It.NextSchObject;
    End;
    TS.SchIterator_Destroy(It);
    For I := 0 To L.Count - 1 Do
    Begin
        O := L.Items[I];
        TS.RemoveSchObject(O);
        SchServer.RobotManager.SendMessage(TS.I_ObjectAddress, c_BroadCast, SCHM_PrimitiveRegistration, O.I_ObjectAddress);
    End;
    TT.Add('at ' + IntToStr(PadX) + ' took off ' + IntToStr(L.Count));
End;

Procedure RemoveSpareTestPads;
Begin
    TT := TStringList.Create;
    Client.ShowDocument(Client.OpenDocument('SCH', TBase + 'Power B3.SchDoc'));
    TS := SchServer.GetSchDocumentByPath(TBase + 'Power B3.SchDoc');
    If TS = Nil Then
        TT.Add('FAILED: sheet not open')
    Else
    Begin
        SchServer.ProcessControl.PreProcess(TS, '');
        TakeOffSheet(330);
        TakeOffSheet(420);
        SchServer.ProcessControl.PostProcess(TS, '');
        TS.GraphicallyInvalidate;
        TT.Add('all done');
    End;
    TT.SaveToFile(TBase + 'scripts\RemoveSpareTestPads.log');
End;
