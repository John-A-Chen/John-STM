{ Desk Cube board 3: writes the chosen manufacturer and part number onto every part on the four sheets.
  The list is PartNumbers.txt: reference | manufacturer | part number | fitted.
  It fills in fields that are already there and adds the ones that are missing. Safe to run again. }

Const
    NBase = 'C:\Users\John\Documents\GitHub\John STM\hardware\pcb\altium-board3\';

Var
    NLog : TStringList;
    NList : TStringList;

Function Piece(S : String; N : Integer) : String;
Var I, K : Integer; R : String;
Begin
    R := ''; K := 1;
    For I := 1 To Length(S) Do
    Begin
        If Copy(S, I, 1) = '|' Then K := K + 1
        Else If K = N Then R := R + Copy(S, I, 1);
    End;
    Result := R;
End;

Function LineFor(D : String) : String;
Var I : Integer;
Begin
    Result := '';
    For I := 0 To NList.Count - 1 Do
        If Piece(NList[I], 1) = D Then Result := NList[I];
End;

Procedure PutField(C : ISch_Component; Name, Text : String; AddIt : Boolean);
Var I : ISch_Iterator; Q : ISch_Parameter; Found : Boolean;
Begin
    Found := False;
    I := C.SchIterator_Create;
    I.AddFilter_ObjectSet(MkSet(eParameter));
    Q := I.FirstSchObject;
    While Q <> Nil Do
    Begin
        If Q.Name = Name Then
        Begin
            Found := True;
            If Q.Text <> Text Then
            Begin
                SchServer.RobotManager.SendMessage(Q.I_ObjectAddress, c_BroadCast, SCHM_BeginModify, c_NoEventData);
                Q.Text := Text;
                SchServer.RobotManager.SendMessage(Q.I_ObjectAddress, c_BroadCast, SCHM_EndModify, c_NoEventData);
            End;
        End;
        Q := I.NextSchObject;
    End;
    C.SchIterator_Destroy(I);
    If Found Or (Not AddIt) Then Exit;
    Q := SchServer.SchObjectFactory(eParameter, eCreate_Default);
    Q.Name := Name;
    Q.Text := Text;
    Q.IsHidden := True;
    Q.ShowName := False;
    Q.Location := Point(C.Location.X, C.Location.Y);
    C.AddSchObject(Q);
    SchServer.RobotManager.SendMessage(C.I_ObjectAddress, c_BroadCast, SCHM_PrimitiveRegistration, Q.I_ObjectAddress);
End;

Procedure DoSheet(FileName : String);
Var D : IServerDocument; S : ISch_Document; I : ISch_Iterator; C : ISch_Component; L : String; N : Integer;
Begin
    D := Client.OpenDocument('SCH', NBase + FileName);
    If D = Nil Then Begin NLog.Add('cannot open ' + FileName); Exit; End;
    Client.ShowDocument(D);
    S := SchServer.GetSchDocumentByPath(NBase + FileName);
    If S = Nil Then Begin NLog.Add('no sheet ' + FileName); Exit; End;
    N := 0;
    SchServer.ProcessControl.PreProcess(S, '');
    I := S.SchIterator_Create;
    I.AddFilter_ObjectSet(MkSet(eSchComponent));
    C := I.FirstSchObject;
    While C <> Nil Do
    Begin
        L := LineFor(C.Designator.Text);
        If L <> '' Then
        Begin
            PutField(C, 'Manufacturer', Piece(L, 2), True);
            PutField(C, 'Manufacturer Part Number', Piece(L, 3), True);
            PutField(C, 'Manufacturer Code', Piece(L, 3), False);
            PutField(C, 'Fitted', Piece(L, 4), True);
            { These no longer match the part they were placed as, so drop the link to the old library entry. }
            If Pos(' ' + C.Designator.Text + ' ', ' F1 L1 L2 L3 D9 D10 U4 P2 Q1 Q3 Q4 J1 SW1 SW2 U11 ') > 0 Then
            Begin
                C.VaultGUID := '';
                C.ItemGUID := '';
                C.RevisionGUID := '';
                C.DesignItemId := Piece(L, 3);
                PutField(C, 'NexarPartId', '', False);
            End;
            If C.Designator.Text = 'F1' Then
            Begin
                PutField(C, 'Fuse Current', '2A', False);
                PutField(C, 'Digikey Description', 'FUSE BOARD MNT 2A 63VDC 1206', False);
                C.ComponentDescription := 'FUSE BOARD MNT 2A 63VDC 1206';
            End;
            If C.Designator.Text = 'L1' Then C.ComponentDescription := 'Shielded Power Inductor 0.47uH';
            If C.Designator.Text = 'U4' Then C.ComponentDescription := 'ACCEL 2-16G I2C/SPI 12LGA';
            If C.Designator.Text = 'P2' Then C.Comment.Text := 'S2B-PH-K-S';
            If (C.Designator.Text = 'L1') Or (C.Designator.Text = 'L2') Or (C.Designator.Text = 'L3') Or (C.Designator.Text = 'U4') Or (C.Designator.Text = 'D10') Then C.Comment.Text := Piece(L, 3);
            If C.Designator.Text = 'R20' Then C.ComponentDescription := 'Thermistor 10k, B 3435, bead on 52 mm leads';
            If (C.Designator.Text = 'L2') Or (C.Designator.Text = 'L3') Then
            Begin
                PutField(C, 'Inductance', '1.2uH', False);
                C.ComponentDescription := 'Shielded Power Inductor 1.2uH';
            End;
            N := N + 1;
        End;
        C := I.NextSchObject;
    End;
    S.SchIterator_Destroy(I);
    SchServer.ProcessControl.PostProcess(S, '');
    S.GraphicallyInvalidate;
    D.Modified := True;
    D.DoFileSave('');
    NLog.Add(FileName + ': ' + IntToStr(N) + ' parts');
End;

Procedure SetPartNumbers;
Begin
    NLog := TStringList.Create;
    NList := TStringList.Create;
    NList.LoadFromFile(NBase + 'scripts\PartNumbers.txt');
    NLog.Add(IntToStr(NList.Count) + ' lines');
    DoSheet('MCU U575.SchDoc');
    DoSheet('Power B3.SchDoc');
    DoSheet('Peripherals B3.SchDoc');
    DoSheet('Screen B3.SchDoc');
    NLog.Add('done');
    NLog.SaveToFile(NBase + 'scripts\SetPartNumbers.log');
End;
