codeunit 60187 "Store Dashboard Mgt."
{
    // Works out the figures behind the admin dashboard endpoints (pages
    // 60189-60193). Nothing is stored: every call reads the sources again.
    //
    // Where each figure comes from:
    //  - Purchase orders: released Purchase Orders (Purchase Lines), plus the
    //    posted invoices of orders that have since been fully invoiced and
    //    deleted. Month = Order Date. Department = the line's Shortcut
    //    Dimension 2 (else the header's). Amount = Line Amount, excl. VAT.
    //  - Purchased: confirmed GRNs (Status Approved). Month = Date Received.
    //    Department = the GRN's Department Code. Amount = qty x Unit Cost.
    //  - Issued / Returned: the Employee Items custody rows. Month = Date
    //    Allocated / Date Returned. Department = the employee's department
    //    (Global Dimension 2). A row with a Tag No. (or a Fixed Asset) is an
    //    Asset, valued at the unit's Asset Register Unit Cost; anything else
    //    is Inventory, valued at the item's average Inventory Register cost.
    //  - Balances and custody: the Asset Register (not disposed) and the
    //    Inventory Register as they stand now.
    //
    // Fixed Asset lines are "Asset", Item lines are "Inventory". All amounts
    // are excluding VAT, the same basis as the registers.
    Permissions =
        tabledata "Store Asset Register" = R,
        tabledata "Store Inventory Register" = R,
        tabledata "Store Asset Category" = R,
        tabledata "Store Inventory Category" = R,
        tabledata "Custom GRN Header" = R,
        tabledata "Custom GRN Lines" = R,
        tabledata "Purchase Header" = R,
        tabledata "Purchase Line" = R,
        tabledata "Purch. Inv. Header" = R,
        tabledata "Purch. Inv. Line" = R,
        tabledata "Employee Items" = R,
        tabledata Employee = R,
        tabledata "Dimension Value" = R,
        tabledata Location = R,
        tabledata Item = R;

    var
        TempWork: Record "Store Dashboard Buffer" temporary;
        BucketIndex: Dictionary of [Text, Integer];
        SeenItems: Dictionary of [Text, Boolean];
        DepartmentNames: Dictionary of [Text, Text];
        EmployeeDepartments: Dictionary of [Text, Text];
        ItemUnitCosts: Dictionary of [Text, Decimal];
        ItemRegisterEntries: Dictionary of [Text, Integer];
        NextEntryNo: Integer;
        PeriodFrom: Date;
        PeriodTo: Date;
        InvalidDateFilterErr: Label 'The date filter "%1" does not contain any dates.', Comment = '%1 = the date filter that was sent';
        // Kinds of stock movement, for AddFlow.
        FlowPurchased: Integer;
        FlowReturned: Integer;
        FlowIssued: Integer;
        FlowDisposed: Integer;

    // ---------------------------------------------------------------------
    // Endpoints
    // ---------------------------------------------------------------------

    // Items 1, 3-8: one row per activity, category, month and department.
    procedure LoadMonthlyActivity(var Target: Record "Store Dashboard Buffer" temporary; DateFilterText: Text)
    begin
        ResolvePeriod(DateFilterText, PeriodFrom, PeriodTo);
        ResetWork();
        AddPurchaseOrders();
        AddGRNPurchases();
        AddCustodyActivity();
        CopyWorkTo(Target);
    end;

    // Item 2: asset lines (class, type, description, model) ranked by value.
    procedure LoadTopAssets(var Target: Record "Store Dashboard Buffer" temporary)
    var
        AssetRegister: Record "Store Asset Register";
        Template: Record "Store Dashboard Buffer" temporary;
        Rank: Integer;
    begin
        PeriodFrom := 0D;
        PeriodTo := Today();
        ResetWork();
        AssetRegister.SetFilter("Availability Status", '<>%1', AssetRegister."Availability Status"::Disposed);
        if AssetRegister.FindSet() then
            repeat
                Clear(Template);
                Template.Category := Template.Category::Asset;
                Template."Class Code" := AssetRegister.Category;
                Template."Class Name" := AssetClassName(AssetRegister.Category);
                Template."Type Code" := AssetRegister."Type";
                Template.Description := AssetRegister.Description;
                Template.Model := AssetRegister.Model;
                Template."Unit of Measure Code" := AssetRegister."Unit of Measure Code";
                AddFigures(Template,
                    StrSubstNo('%1|%2|%3|%4', AssetRegister.Category, AssetRegister."Type", AssetRegister.Description, AssetRegister.Model),
                    Format(AssetRegister."Entry No."), AssetRegister."Physical Count", AssetRegister."Total Cost");
            until AssetRegister.Next() = 0;

        TempWork.Reset();
        TempWork.SetCurrentKey(Amount);
        TempWork.Ascending(false);
        if TempWork.FindSet() then
            repeat
                Rank += 1;
                TempWork.Rank := Rank;
                TempWork.Modify();
            until TempWork.Next() = 0;
        CopyWorkTo(Target);
    end;

    // Items 9, 10: what is held where, in store or issued, by asset class.
    procedure LoadCustody(var Target: Record "Store Dashboard Buffer" temporary)
    begin
        LoadHoldings(Target, true);
    end;

    // Items 11, 12: the same holdings without the location, for the balance pies.
    procedure LoadBalances(var Target: Record "Store Dashboard Buffer" temporary)
    begin
        LoadHoldings(Target, false);
    end;

    // Items 13, 14: Beginning + Purchased + Returned - Issued - Disposed = Ending,
    // per asset description / inventory item, for the period asked for.
    //
    // The ending balance is anchored on what the registers hold today, wound
    // back by everything that moved after the period; the beginning balance
    // is then the ending balance less the period's own movements. So the
    // equation always adds up, and today's figures match the registers.
    procedure LoadMovements(var Target: Record "Store Dashboard Buffer" temporary; DateFilterText: Text)
    begin
        ResolvePeriod(DateFilterText, PeriodFrom, PeriodTo);
        ResetWork();
        AddCurrentStoreBalances();
        AddGRNFlows();
        AddCustodyFlows();
        AddDisposalFlows();
        FinishMovements();
        CopyWorkTo(Target);
    end;

    // The period a date filter covers. No filter: the last 12 months,
    // from the first day of the month 11 months ago up to today.
    procedure ResolvePeriod(DateFilterText: Text; var FromDate: Date; var ToDate: Date)
    var
        DateRec: Record Date;
    begin
        if DateFilterText = '' then begin
            ToDate := Today();
            FromDate := CalcDate('<-CM-11M>', ToDate);
            exit;
        end;
        DateRec.SetRange("Period Type", DateRec."Period Type"::Date);
        DateRec.SetFilter("Period Start", DateFilterText);
        if not DateRec.FindFirst() then
            Error(InvalidDateFilterErr, DateFilterText);
        FromDate := DateRec."Period Start";
        DateRec.FindLast();
        ToDate := DateRec."Period Start";
        // An open-ended filter (only "ge" or only "le") runs to the ends of the
        // calendar: treat those as "from the start" and "up to today".
        if FromDate <= DMY2Date(1, 1, 1900) then
            FromDate := 0D;
        if ToDate >= DMY2Date(31, 12, 9000) then
            ToDate := Today();
    end;

    // ---------------------------------------------------------------------
    // Monthly activity
    // ---------------------------------------------------------------------

    local procedure AddPurchaseOrders()
    var
        PurchHeader: Record "Purchase Header";
        PurchLine: Record "Purchase Line";
        OpenOrder: Record "Purchase Header";
        PurchInvHeader: Record "Purch. Inv. Header";
        PurchInvLine: Record "Purch. Inv. Line";
        DeptCode: Code[30];
    begin
        // Orders still open (released, not yet fully invoiced).
        PurchHeader.SetRange("Document Type", PurchHeader."Document Type"::Order);
        PurchHeader.SetRange(Status, PurchHeader.Status::Released);
        PurchHeader.SetRange("Order Date", PeriodFrom, PeriodTo);
        if PurchHeader.FindSet() then
            repeat
                PurchLine.SetRange("Document Type", PurchHeader."Document Type");
                PurchLine.SetRange("Document No.", PurchHeader."No.");
                PurchLine.SetFilter(Type, '%1|%2', PurchLine.Type::Item, PurchLine.Type::"Fixed Asset");
                if PurchLine.FindSet() then
                    repeat
                        DeptCode := PurchLine."Shortcut Dimension 2 Code";
                        if DeptCode = '' then
                            DeptCode := PurchHeader."Shortcut Dimension 2 Code";
                        AddActivity("Store Dash. Activity"::PurchaseOrder, CategoryForLineType(PurchLine.Type),
                            PurchHeader."Order Date", DeptCode, PurchLine."No.", PurchLine.Quantity, PurchLine."Line Amount");
                    until PurchLine.Next() = 0;
            until PurchHeader.Next() = 0;

        // Orders that were fully invoiced, so BC deleted them: count them from
        // their posted invoices. An order still open is already counted above.
        PurchInvHeader.SetFilter("Order No.", '<>%1', '');
        PurchInvHeader.SetRange("Order Date", PeriodFrom, PeriodTo);
        if PurchInvHeader.FindSet() then
            repeat
                if not OpenOrder.Get(OpenOrder."Document Type"::Order, PurchInvHeader."Order No.") then begin
                    PurchInvLine.SetRange("Document No.", PurchInvHeader."No.");
                    PurchInvLine.SetFilter(Type, '%1|%2', PurchInvLine.Type::Item, PurchInvLine.Type::"Fixed Asset");
                    if PurchInvLine.FindSet() then
                        repeat
                            DeptCode := PurchInvLine."Shortcut Dimension 2 Code";
                            if DeptCode = '' then
                                DeptCode := PurchInvHeader."Shortcut Dimension 2 Code";
                            AddActivity("Store Dash. Activity"::PurchaseOrder, CategoryForLineType(PurchInvLine.Type),
                                PurchInvHeader."Order Date", DeptCode, PurchInvLine."No.", PurchInvLine.Quantity, PurchInvLine."Line Amount");
                        until PurchInvLine.Next() = 0;
                end;
            until PurchInvHeader.Next() = 0;
    end;

    local procedure AddGRNPurchases()
    var
        GRNHeader: Record "Custom GRN Header";
        GRNLine: Record "Custom GRN Lines";
        ReceivedOn: Date;
    begin
        GRNHeader.SetRange(Status, GRNHeader.Status::Approved);
        if GRNHeader.FindSet() then
            repeat
                ReceivedOn := GRNReceivedDate(GRNHeader);
                if InPeriod(ReceivedOn) then begin
                    GRNLine.SetRange("Document No.", GRNHeader."No.");
                    GRNLine.SetFilter(Type, '%1|%2', GRNLine.Type::Item, GRNLine.Type::"Fixed Asset");
                    if GRNLine.FindSet() then
                        repeat
                            AddActivity("Store Dash. Activity"::Purchased, CategoryForLineType(GRNLine.Type),
                                ReceivedOn, GRNHeader."Department Code", GRNItemKey(GRNLine),
                                GRNLine."Quantity To Receive", Round(GRNLine."Quantity To Receive" * GRNLine."Unit Cost", 0.01));
                        until GRNLine.Next() = 0;
                end;
            until GRNHeader.Next() = 0;
    end;

    local procedure AddCustodyActivity()
    var
        IssuedItem: Record "Employee Items";
        ReturnedItem: Record "Employee Items";
        Category: Enum "Store Dash. Category";
        Qty: Decimal;
    begin
        IssuedItem.SetRange(Allocated, true);
        IssuedItem.SetRange("Date Allocated", PeriodStartDateTime(), PeriodEndDateTime());
        if IssuedItem.FindSet() then
            repeat
                Category := CustodyCategory(IssuedItem);
                Qty := CustodyQuantity(IssuedItem);
                AddActivity("Store Dash. Activity"::Issued, Category, DT2Date(IssuedItem."Date Allocated"),
                    EmployeeDepartment(IssuedItem."Employee No."), CustodyItemKey(IssuedItem, Category),
                    Qty, Round(Qty * CustodyUnitCost(IssuedItem, Category), 0.01));
            until IssuedItem.Next() = 0;

        ReturnedItem.SetRange(Returned, true);
        ReturnedItem.SetRange("Date Returned", PeriodStartDateTime(), PeriodEndDateTime());
        if ReturnedItem.FindSet() then
            repeat
                Category := CustodyCategory(ReturnedItem);
                Qty := CustodyQuantity(ReturnedItem);
                AddActivity("Store Dash. Activity"::Returned, Category, DT2Date(ReturnedItem."Date Returned"),
                    EmployeeDepartment(ReturnedItem."Employee No."), CustodyItemKey(ReturnedItem, Category),
                    Qty, Round(Qty * CustodyUnitCost(ReturnedItem, Category), 0.01));
            until ReturnedItem.Next() = 0;
    end;

    local procedure AddActivity(Activity: Enum "Store Dash. Activity"; Category: Enum "Store Dash. Category"; OnDate: Date; DeptCode: Code[30]; ItemKey: Text; Qty: Decimal; Amt: Decimal)
    var
        Template: Record "Store Dashboard Buffer" temporary;
        BucketKey: Text;
    begin
        if not InPeriod(OnDate) then
            exit;
        Clear(Template);
        Template.Activity := Activity;
        Template.Category := Category;
        SetMonth(Template, OnDate);
        Template."Department Code" := DeptCode;
        Template."Department Name" := CopyStr(DepartmentName(DeptCode), 1, MaxStrLen(Template."Department Name"));
        BucketKey := StrSubstNo('%1|%2|%3|%4', Activity.AsInteger(), Category.AsInteger(), Format(Template."Period Start", 0, 9), DeptCode);
        AddFigures(Template, BucketKey, ItemKey, Qty, Amt);
    end;

    // ---------------------------------------------------------------------
    // Custody and balances
    // ---------------------------------------------------------------------

    local procedure LoadHoldings(var Target: Record "Store Dashboard Buffer" temporary; ByLocation: Boolean)
    var
        AssetRegister: Record "Store Asset Register";
        InventoryRegister: Record "Store Inventory Register";
        Template: Record "Store Dashboard Buffer" temporary;
        BucketKey: Text;
    begin
        PeriodFrom := 0D;
        PeriodTo := Today();
        ResetWork();

        AssetRegister.SetFilter("Availability Status", '<>%1', AssetRegister."Availability Status"::Disposed);
        if AssetRegister.FindSet() then
            repeat
                Clear(Template);
                Template.Category := Template.Category::Asset;
                if AssetRegister."Availability Status" = AssetRegister."Availability Status"::Issued then
                    Template."Custody Status" := Template."Custody Status"::Issued
                else
                    Template."Custody Status" := Template."Custody Status"::InStore;
                Template."Class Code" := AssetRegister.Category;
                Template."Class Name" := AssetClassName(AssetRegister.Category);
                if ByLocation then
                    SetLocation(Template, AssetRegister."Location Code");
                BucketKey := StrSubstNo('A|%1|%2|%3', Template."Custody Status".AsInteger(), Template."Location Code", AssetRegister.Category);
                AddFigures(Template, BucketKey, AssetRegister.Description, AssetRegister."Physical Count", AssetRegister."Total Cost");
            until AssetRegister.Next() = 0;

        InventoryRegister.SetFilter(Quantity, '<>0');
        if InventoryRegister.FindSet() then
            repeat
                Clear(Template);
                Template.Category := Template.Category::Inventory;
                Template."Custody Status" := Template."Custody Status"::InStore;
                Template."Class Code" := InventoryRegister.Category;
                Template."Class Name" := InventoryClassName(InventoryRegister.Category);
                if ByLocation then
                    SetLocation(Template, InventoryRegister."Location Code");
                BucketKey := StrSubstNo('I|%1|%2', Template."Location Code", InventoryRegister.Category);
                AddFigures(Template, BucketKey, InventoryItemKey(InventoryRegister."Item No.", InventoryRegister.Description),
                    InventoryRegister.Quantity, Round(InventoryRegister.Quantity * InventoryRegister."Unit Cost", 0.01));
            until InventoryRegister.Next() = 0;

        CopyWorkTo(Target);
    end;

    // ---------------------------------------------------------------------
    // Movements
    // ---------------------------------------------------------------------

    local procedure AddCurrentStoreBalances()
    var
        AssetRegister: Record "Store Asset Register";
        InventoryRegister: Record "Store Inventory Register";
        Template: Record "Store Dashboard Buffer" temporary;
    begin
        // Today's in-store balance goes in the Ending fields first;
        // FinishMovements winds it back to the end of the period.
        AssetRegister.SetRange("Availability Status", AssetRegister."Availability Status"::Available);
        if AssetRegister.FindSet() then
            repeat
                AssetMovementTemplate(AssetRegister, Template);
                GetBucket(Template, AssetMovementKey(AssetRegister));
                TempWork."Ending Qty." += AssetRegister."Physical Count";
                TempWork."Ending Value" += AssetRegister."Total Cost";
                TempWork.Modify();
            until AssetRegister.Next() = 0;

        InventoryRegister.SetFilter(Quantity, '<>0');
        if InventoryRegister.FindSet() then
            repeat
                InventoryMovementTemplate(InventoryRegister."Item No.", InventoryRegister.Description, Template);
                GetBucket(Template, InventoryMovementKey(InventoryRegister."Item No.", InventoryRegister.Description));
                TempWork."Ending Qty." += InventoryRegister.Quantity;
                TempWork."Ending Value" += Round(InventoryRegister.Quantity * InventoryRegister."Unit Cost", 0.01);
                TempWork.Modify();
            until InventoryRegister.Next() = 0;
    end;

    local procedure AddGRNFlows()
    var
        GRNHeader: Record "Custom GRN Header";
        GRNLine: Record "Custom GRN Lines";
        AssetRegister: Record "Store Asset Register";
        Template: Record "Store Dashboard Buffer" temporary;
        ReceivedOn: Date;
        Qty: Decimal;
        Value: Decimal;
    begin
        GRNHeader.SetRange(Status, GRNHeader.Status::Approved);
        if GRNHeader.FindSet() then
            repeat
                ReceivedOn := GRNReceivedDate(GRNHeader);
                if (ReceivedOn <> 0D) and (ReceivedOn >= PeriodFrom) then begin
                    GRNLine.SetRange("Document No.", GRNHeader."No.");
                    GRNLine.SetFilter(Type, '%1|%2', GRNLine.Type::Item, GRNLine.Type::"Fixed Asset");
                    if GRNLine.FindSet() then
                        repeat
                            Qty := GRNLine."Quantity To Receive";
                            Value := Round(Qty * GRNLine."Unit Cost", 0.01);
                            if GRNLine.Type = GRNLine.Type::"Fixed Asset" then begin
                                // Only lines that reached the Asset Register: anything
                                // else is not part of the register balance either.
                                if (GRNLine."Register Entry No." <> 0) and AssetRegister.Get(GRNLine."Register Entry No.") then begin
                                    AssetMovementTemplate(AssetRegister, Template);
                                    AddFlow(Template, AssetMovementKey(AssetRegister), ReceivedOn, FlowPurchased, Qty, Value);
                                end;
                            end else
                                if GRNLine."Inventory Entry No." <> 0 then begin
                                    InventoryMovementTemplate(GRNLine."No.", GRNLine.Description, Template);
                                    AddFlow(Template, InventoryMovementKey(GRNLine."No.", GRNLine.Description), ReceivedOn, FlowPurchased, Qty, Value);
                                end;
                        until GRNLine.Next() = 0;
                end;
            until GRNHeader.Next() = 0;
    end;

    local procedure AddCustodyFlows()
    var
        IssuedItem: Record "Employee Items";
        ReturnedItem: Record "Employee Items";
    begin
        // Everything from the period start on: what falls after the period
        // is needed too, to wind today's balance back (see AddFlow).
        IssuedItem.SetRange(Allocated, true);
        if PeriodFrom <> 0D then
            IssuedItem.SetFilter("Date Allocated", '>=%1', PeriodStartDateTime());
        if IssuedItem.FindSet() then
            repeat
                AddCustodyFlow(IssuedItem, DT2Date(IssuedItem."Date Allocated"), FlowIssued);
            until IssuedItem.Next() = 0;

        ReturnedItem.SetRange(Returned, true);
        if PeriodFrom <> 0D then
            ReturnedItem.SetFilter("Date Returned", '>=%1', PeriodStartDateTime());
        if ReturnedItem.FindSet() then
            repeat
                AddCustodyFlow(ReturnedItem, DT2Date(ReturnedItem."Date Returned"), FlowReturned);
            until ReturnedItem.Next() = 0;
    end;

    local procedure AddCustodyFlow(var EmployeeItem: Record "Employee Items"; OnDate: Date; FlowKind: Integer)
    var
        AssetRegister: Record "Store Asset Register";
        Template: Record "Store Dashboard Buffer" temporary;
        Category: Enum "Store Dash. Category";
        Qty: Decimal;
    begin
        Category := CustodyCategory(EmployeeItem);
        Qty := CustodyQuantity(EmployeeItem);
        if Category = Category::Asset then begin
            // An asset that is not on the Asset Register is not in its
            // balance either, so it is left out of the movement.
            if not FindAssetByTag(EmployeeItem."Tag No.", AssetRegister) then
                exit;
            AssetMovementTemplate(AssetRegister, Template);
            AddFlow(Template, AssetMovementKey(AssetRegister), OnDate, FlowKind, Qty, Round(Qty * AssetRegister."Unit Cost", 0.01));
        end else begin
            InventoryMovementTemplate(EmployeeItem."Item No.", EmployeeItem.Description, Template);
            AddFlow(Template, InventoryMovementKey(EmployeeItem."Item No.", EmployeeItem.Description), OnDate, FlowKind,
                Qty, Round(Qty * ItemUnitCost(EmployeeItem."Item No."), 0.01));
        end;
    end;

    local procedure AddDisposalFlows()
    var
        AssetRegister: Record "Store Asset Register";
        Template: Record "Store Dashboard Buffer" temporary;
        DisposedOn: Date;
    begin
        AssetRegister.SetRange("Availability Status", AssetRegister."Availability Status"::Disposed);
        if AssetRegister.FindSet() then
            repeat
                DisposedOn := AssetRegister."Disposal Date";
                if DisposedOn = 0D then
                    DisposedOn := AssetRegister."Disposal Approval Date";
                if (DisposedOn <> 0D) and (DisposedOn >= PeriodFrom) then begin
                    AssetMovementTemplate(AssetRegister, Template);
                    AddFlow(Template, AssetMovementKey(AssetRegister), DisposedOn, FlowDisposed, AssetRegister."Physical Count", AssetRegister."Total Cost");
                end;
            until AssetRegister.Next() = 0;
    end;

    local procedure AddFlow(var Template: Record "Store Dashboard Buffer" temporary; BucketKey: Text; OnDate: Date; FlowKind: Integer; Qty: Decimal; Value: Decimal)
    begin
        if (OnDate = 0D) or (OnDate < PeriodFrom) then
            exit;
        GetBucket(Template, BucketKey);
        if OnDate > PeriodTo then
            // After the period: undone when winding today's balance back.
            case FlowKind of
                FlowPurchased, FlowReturned:
                    begin
                        TempWork."After In Qty." += Qty;
                        TempWork."After In Value" += Value;
                    end;
                FlowIssued, FlowDisposed:
                    begin
                        TempWork."After Out Qty." += Qty;
                        TempWork."After Out Value" += Value;
                    end;
            end
        else
            case FlowKind of
                FlowPurchased:
                    begin
                        TempWork."Purchased Qty." += Qty;
                        TempWork."Purchased Value" += Value;
                    end;
                FlowReturned:
                    begin
                        TempWork."Returned Qty." += Qty;
                        TempWork."Returned Value" += Value;
                    end;
                FlowIssued:
                    begin
                        TempWork."Issued Qty." += Qty;
                        TempWork."Issued Value" += Value;
                    end;
                FlowDisposed:
                    begin
                        TempWork."Disposed Qty." += Qty;
                        TempWork."Disposed Value" += Value;
                    end;
            end;
        TempWork.Modify();
    end;

    local procedure FinishMovements()
    begin
        TempWork.Reset();
        if TempWork.FindSet() then
            repeat
                // Today's balance, wound back to the end of the period...
                TempWork."Ending Qty." := TempWork."Ending Qty." - TempWork."After In Qty." + TempWork."After Out Qty.";
                TempWork."Ending Value" := TempWork."Ending Value" - TempWork."After In Value" + TempWork."After Out Value";
                // ...and back again over the period itself to its start.
                TempWork."Beginning Qty." := TempWork."Ending Qty." - TempWork."Purchased Qty." - TempWork."Returned Qty."
                    + TempWork."Issued Qty." + TempWork."Disposed Qty.";
                TempWork."Beginning Value" := TempWork."Ending Value" - TempWork."Purchased Value" - TempWork."Returned Value"
                    + TempWork."Issued Value" + TempWork."Disposed Value";
                TempWork."After In Qty." := 0;
                TempWork."After In Value" := 0;
                TempWork."After Out Qty." := 0;
                TempWork."After Out Value" := 0;
                if IsEmptyMovement(TempWork) then
                    TempWork.Delete()
                else
                    TempWork.Modify();
            until TempWork.Next() = 0;
    end;

    local procedure IsEmptyMovement(Movement: Record "Store Dashboard Buffer" temporary): Boolean
    begin
        exit((Movement."Beginning Qty." = 0) and (Movement."Purchased Qty." = 0) and (Movement."Returned Qty." = 0)
            and (Movement."Issued Qty." = 0) and (Movement."Disposed Qty." = 0) and (Movement."Ending Qty." = 0)
            and (Movement."Beginning Value" = 0) and (Movement."Ending Value" = 0));
    end;

    local procedure AssetMovementKey(AssetRegister: Record "Store Asset Register"): Text
    begin
        exit(StrSubstNo('A|%1|%2', AssetRegister.Category, AssetRegister.Description));
    end;

    local procedure AssetMovementTemplate(AssetRegister: Record "Store Asset Register"; var Template: Record "Store Dashboard Buffer" temporary)
    begin
        Clear(Template);
        Template.Category := Template.Category::Asset;
        Template."Class Code" := AssetRegister.Category;
        Template."Class Name" := AssetClassName(AssetRegister.Category);
        Template.Description := AssetRegister.Description;
        Template."Unit of Measure Code" := AssetRegister."Unit of Measure Code";
    end;

    local procedure InventoryMovementKey(ItemNo: Code[20]; Description: Text): Text
    begin
        exit('I|' + InventoryItemKey(ItemNo, Description));
    end;

    local procedure InventoryMovementTemplate(ItemNo: Code[20]; FallbackDescription: Text; var Template: Record "Store Dashboard Buffer" temporary)
    var
        InventoryRegister: Record "Store Inventory Register";
        Item: Record Item;
    begin
        Clear(Template);
        Template.Category := Template.Category::Inventory;
        Template."Item No." := ItemNo;
        if FindInventoryRow(ItemNo, InventoryRegister) then begin
            Template."Class Code" := InventoryRegister.Category;
            Template."Class Name" := InventoryClassName(InventoryRegister.Category);
            Template.Description := InventoryRegister.Description;
            Template."Unit of Measure Code" := InventoryRegister."Unit of Measure Code";
        end else
            if (ItemNo <> '') and Item.Get(ItemNo) then begin
                Template.Description := Item.Description;
                Template."Unit of Measure Code" := Item."Base Unit of Measure";
            end;
        if Template.Description = '' then
            Template.Description := CopyStr(FallbackDescription, 1, MaxStrLen(Template.Description));
    end;

    // ---------------------------------------------------------------------
    // Buckets
    // ---------------------------------------------------------------------

    local procedure ResetWork()
    begin
        TempWork.Reset();
        TempWork.DeleteAll();
        Clear(BucketIndex);
        Clear(SeenItems);
        NextEntryNo := 0;
        FlowPurchased := 1;
        FlowReturned := 2;
        FlowIssued := 3;
        FlowDisposed := 4;
    end;

    // Positions TempWork on the bucket for BucketKey, creating it from
    // Template (with zero figures) the first time.
    local procedure GetBucket(var Template: Record "Store Dashboard Buffer" temporary; BucketKey: Text)
    var
        EntryNo: Integer;
    begin
        if BucketIndex.Get(BucketKey, EntryNo) then begin
            TempWork.Get(EntryNo);
            exit;
        end;
        NextEntryNo += 1;
        TempWork := Template;
        TempWork."Entry No." := NextEntryNo;
        TempWork."Period From" := PeriodFrom;
        TempWork."Period To" := PeriodTo;
        TempWork.Insert();
        BucketIndex.Add(BucketKey, NextEntryNo);
    end;

    // Adds to a bucket's quantity and amount, and counts ItemKey once per bucket.
    local procedure AddFigures(var Template: Record "Store Dashboard Buffer" temporary; BucketKey: Text; ItemKey: Text; Qty: Decimal; Amt: Decimal)
    var
        SeenKey: Text;
    begin
        GetBucket(Template, BucketKey);
        if ItemKey <> '' then begin
            SeenKey := BucketKey + '#' + ItemKey;
            if not SeenItems.ContainsKey(SeenKey) then begin
                SeenItems.Add(SeenKey, true);
                TempWork."Item Count" += 1;
            end;
        end;
        TempWork.Quantity += Qty;
        TempWork.Amount += Amt;
        TempWork.Modify();
    end;

    local procedure CopyWorkTo(var Target: Record "Store Dashboard Buffer" temporary)
    begin
        TempWork.Reset();
        if TempWork.FindSet() then
            repeat
                Target := TempWork;
                Target.Insert();
            until TempWork.Next() = 0;
    end;

    // ---------------------------------------------------------------------
    // Lookups
    // ---------------------------------------------------------------------

    local procedure InPeriod(OnDate: Date): Boolean
    begin
        exit((OnDate <> 0D) and (OnDate >= PeriodFrom) and (OnDate <= PeriodTo));
    end;

    local procedure PeriodStartDateTime(): DateTime
    begin
        if PeriodFrom = 0D then
            exit(0DT);
        exit(CreateDateTime(PeriodFrom, 0T));
    end;

    local procedure PeriodEndDateTime(): DateTime
    begin
        exit(CreateDateTime(PeriodTo, 235959.999T));
    end;

    local procedure SetMonth(var Template: Record "Store Dashboard Buffer" temporary; OnDate: Date)
    begin
        Template."Period Start" := CalcDate('<-CM>', OnDate);
        Template.Year := Date2DMY(OnDate, 3);
        Template.Month := Date2DMY(OnDate, 2);
        Template."Period Name" := CopyStr(Format(OnDate, 0, '<Month Text,3> <Year4>'), 1, MaxStrLen(Template."Period Name"));
    end;

    local procedure SetLocation(var Template: Record "Store Dashboard Buffer" temporary; LocationCode: Code[10])
    var
        Location: Record Location;
    begin
        Template."Location Code" := LocationCode;
        if (LocationCode <> '') and Location.Get(LocationCode) then begin
            Template."Location Name" := CopyStr(Location.Name, 1, MaxStrLen(Template."Location Name"));
            Template."Location Group" := Location."Store Dashboard Group";
            if Template."Location Group" = Template."Location Group"::Unassigned then
                Template."Location Group" := LocationGroupFromName(Location.Code + ' ' + Location.Name);
        end;
    end;

    // The location's group, read from the words in its code and name, for
    // locations whose Dashboard Group was not set by hand. Checked in this
    // order, so "Fortune Terminal" counts as Fortune Warehouse.
    local procedure LocationGroupFromName(CodeAndName: Text): Enum "Store Dash. Location Group"
    begin
        CodeAndName := UpperCase(CodeAndName);
        case true of
            CodeAndName.Contains('FORTUNE'):
                exit("Store Dash. Location Group"::FortuneWarehouse);
            CodeAndName.Contains('BEHERAWI'):
                exit("Store Dash. Location Group"::BeherawiStore);
            CodeAndName.Contains('TERMINAL'):
                exit("Store Dash. Location Group"::Terminal);
            CodeAndName.Contains('FRANCHISE'), CodeAndName.Contains('SHOP'):
                exit("Store Dash. Location Group"::FranchiseShop);
            CodeAndName.Contains('REGION'):
                exit("Store Dash. Location Group"::Region);
            CodeAndName.Contains('HQ'), CodeAndName.Contains('HEAD OFFICE'), CodeAndName.Contains('HEADQUARTER'):
                exit("Store Dash. Location Group"::HQ);
        end;
        exit("Store Dash. Location Group"::Other);
    end;

    local procedure GRNReceivedDate(GRNHeader: Record "Custom GRN Header"): Date
    begin
        if GRNHeader."Date Received" <> 0D then
            exit(GRNHeader."Date Received");
        exit(GRNHeader."Document Date");
    end;

    local procedure GRNItemKey(GRNLine: Record "Custom GRN Lines"): Text
    begin
        // Assets: one Fixed Asset card per unit, so count kinds (class and
        // type) instead of cards. Items: the item number.
        if (GRNLine.Type = GRNLine.Type::"Fixed Asset") and (GRNLine.Category <> '') then
            exit(StrSubstNo('%1|%2', GRNLine.Category, GRNLine."Asset Type"));
        exit(GRNLine."No.");
    end;

    local procedure CategoryForLineType(LineType: Enum "Purchase Line Type"): Enum "Store Dash. Category"
    begin
        if LineType = LineType::"Fixed Asset" then
            exit("Store Dash. Category"::Asset);
        exit("Store Dash. Category"::Inventory);
    end;

    // A custody row is an asset when it carries a tag or a Fixed Asset (a
    // Minor Asset with no card is recorded with a blank Item Type and its
    // tag); an Item row is a consumable.
    local procedure CustodyCategory(EmployeeItem: Record "Employee Items"): Enum "Store Dash. Category"
    begin
        if (EmployeeItem."Tag No." <> '') or (EmployeeItem."Item Type" <> EmployeeItem."Item Type"::Item) then
            exit("Store Dash. Category"::Asset);
        exit("Store Dash. Category"::Inventory);
    end;

    local procedure CustodyQuantity(EmployeeItem: Record "Employee Items"): Decimal
    begin
        if EmployeeItem.Quantity <> 0 then
            exit(EmployeeItem.Quantity);
        exit(1);
    end;

    local procedure CustodyItemKey(EmployeeItem: Record "Employee Items"; Category: Enum "Store Dash. Category"): Text
    var
        AssetRegister: Record "Store Asset Register";
    begin
        if Category = Category::Asset then begin
            if FindAssetByTag(EmployeeItem."Tag No.", AssetRegister) then
                exit(StrSubstNo('%1|%2', AssetRegister.Category, AssetRegister.Description));
            exit(EmployeeItem.Description);
        end;
        exit(InventoryItemKey(EmployeeItem."Item No.", EmployeeItem.Description));
    end;

    local procedure CustodyUnitCost(EmployeeItem: Record "Employee Items"; Category: Enum "Store Dash. Category"): Decimal
    var
        AssetRegister: Record "Store Asset Register";
    begin
        if Category = Category::Asset then begin
            if FindAssetByTag(EmployeeItem."Tag No.", AssetRegister) then
                exit(AssetRegister."Unit Cost");
            exit(0);
        end;
        exit(ItemUnitCost(EmployeeItem."Item No."));
    end;

    local procedure InventoryItemKey(ItemNo: Code[20]; Description: Text): Text
    begin
        if ItemNo <> '' then
            exit(ItemNo);
        exit('D:' + Description);
    end;

    local procedure FindAssetByTag(TagNo: Code[30]; var AssetRegister: Record "Store Asset Register"): Boolean
    begin
        if TagNo = '' then
            exit(false);
        AssetRegister.Reset();
        AssetRegister.SetCurrentKey("Tag No.");
        AssetRegister.SetRange("Tag No.", TagNo);
        exit(AssetRegister.FindFirst());
    end;

    local procedure FindInventoryRow(ItemNo: Code[20]; var InventoryRegister: Record "Store Inventory Register"): Boolean
    var
        EntryNo: Integer;
    begin
        if ItemNo = '' then
            exit(false);
        if not ItemRegisterEntries.Get(ItemNo, EntryNo) then begin
            InventoryRegister.Reset();
            InventoryRegister.SetRange("Item No.", ItemNo);
            if InventoryRegister.FindFirst() then
                EntryNo := InventoryRegister."Entry No.";
            ItemRegisterEntries.Add(ItemNo, EntryNo);
        end;
        if EntryNo = 0 then
            exit(false);
        exit(InventoryRegister.Get(EntryNo));
    end;

    // Average cost of an item over its Inventory Register rows, weighted by
    // quantity; else the first non-zero register cost; else the Item card.
    local procedure ItemUnitCost(ItemNo: Code[20]): Decimal
    var
        InventoryRegister: Record "Store Inventory Register";
        Item: Record Item;
        TotalQty: Decimal;
        TotalValue: Decimal;
        FirstCost: Decimal;
        UnitCost: Decimal;
    begin
        if ItemNo = '' then
            exit(0);
        if ItemUnitCosts.Get(ItemNo, UnitCost) then
            exit(UnitCost);
        InventoryRegister.SetRange("Item No.", ItemNo);
        if InventoryRegister.FindSet() then
            repeat
                if InventoryRegister.Quantity > 0 then begin
                    TotalQty += InventoryRegister.Quantity;
                    TotalValue += InventoryRegister.Quantity * InventoryRegister."Unit Cost";
                end;
                if (FirstCost = 0) and (InventoryRegister."Unit Cost" <> 0) then
                    FirstCost := InventoryRegister."Unit Cost";
            until InventoryRegister.Next() = 0;
        if TotalQty > 0 then
            UnitCost := TotalValue / TotalQty
        else
            UnitCost := FirstCost;
        if (UnitCost = 0) and Item.Get(ItemNo) then
            UnitCost := Item."Unit Cost";
        ItemUnitCosts.Add(ItemNo, UnitCost);
        exit(UnitCost);
    end;

    local procedure DepartmentName(DeptCode: Code[30]): Text
    var
        DimensionValue: Record "Dimension Value";
        Name: Text;
    begin
        if DeptCode = '' then
            exit('');
        if DepartmentNames.Get(DeptCode, Name) then
            exit(Name);
        DimensionValue.SetRange("Global Dimension No.", 2);
        DimensionValue.SetRange(Code, CopyStr(DeptCode, 1, MaxStrLen(DimensionValue.Code)));
        if DimensionValue.FindFirst() then
            Name := DimensionValue.Name;
        DepartmentNames.Add(DeptCode, Name);
        exit(Name);
    end;

    local procedure EmployeeDepartment(EmployeeNo: Code[20]): Code[30]
    var
        Employee: Record Employee;
        DeptCode: Text;
    begin
        if EmployeeNo = '' then
            exit('');
        if not EmployeeDepartments.Get(EmployeeNo, DeptCode) then begin
            if Employee.Get(EmployeeNo) then
                DeptCode := Employee."Global Dimension 2 Code";
            EmployeeDepartments.Add(EmployeeNo, DeptCode);
        end;
        exit(CopyStr(DeptCode, 1, 30));
    end;

    local procedure AssetClassName(ClassCode: Code[10]): Text[100]
    var
        AssetCategory: Record "Store Asset Category";
    begin
        if (ClassCode <> '') and AssetCategory.Get(ClassCode) then
            exit(AssetCategory.Description);
        exit('');
    end;

    local procedure InventoryClassName(ClassCode: Code[10]): Text[100]
    var
        InventoryCategory: Record "Store Inventory Category";
    begin
        if (ClassCode <> '') and InventoryCategory.Get(ClassCode) then
            exit(InventoryCategory.Description);
        exit('');
    end;
}
