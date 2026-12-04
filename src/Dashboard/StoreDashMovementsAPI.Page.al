page 60193 "Store Dash. Movements API"
{
    // Admin dashboard, items 13 and 14: stock movement per line for a period.
    //   beginning + purchased + returned - issued - disposed = ending
    // (qty and value, excl. VAT). Assets: one line per class + description,
    // counting units in the store (Available). Inventory: one line per item.
    // Disposals apply to assets only.
    //
    // The ending balance is today's register balance wound back by everything
    // that moved after the period, so the figures always reconcile to the
    // registers.
    //
    //   api/Kifiya/KifiyaGroup/v1.0/companies(<id>)/storeMovements
    //   A period (default: the last 12 months):
    //       ...?$filter=dateFilter ge 2026-11-01 and dateFilter le 2026-11-30
    //   Assets only:  ...&$filter=category eq 'Asset'
    PageType = API;
    Caption = 'Store Dashboard Movements';
    APIPublisher = 'Kifiya';
    APIGroup = 'KifiyaGroup';
    APIVersion = 'v1.0';
    EntityName = 'storeMovement';
    EntitySetName = 'storeMovements';
    SourceTable = "Store Dashboard Buffer";
    SourceTableTemporary = true;
    ODataKeyFields = "Entry No.";
    DelayedInsert = true;
    Editable = false;
    InsertAllowed = false;
    ModifyAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(content)
        {
            repeater(Rows)
            {
                field(id; Rec."Entry No.")
                {
                    Caption = 'Id';
                }
                field(category; Rec.Category)
                {
                    Caption = 'Category';
                }
                field(classCode; Rec."Class Code")
                {
                    Caption = 'Class';
                }
                field(className; Rec."Class Name")
                {
                    Caption = 'Class Name';
                }
                field(itemNo; Rec."Item No.")
                {
                    Caption = 'Item No.';
                }
                field(description; Rec.Description)
                {
                    Caption = 'Description';
                }
                field(unitOfMeasure; Rec."Unit of Measure Code")
                {
                    Caption = 'Unit of Measure';
                }
                field(beginningQty; Rec."Beginning Qty.")
                {
                    Caption = 'Beginning Qty.';
                }
                field(beginningValue; Rec."Beginning Value")
                {
                    Caption = 'Beginning Value';
                }
                field(purchasedQty; Rec."Purchased Qty.")
                {
                    Caption = 'Purchased Qty.';
                }
                field(purchasedValue; Rec."Purchased Value")
                {
                    Caption = 'Purchased Value';
                }
                field(returnedQty; Rec."Returned Qty.")
                {
                    Caption = 'Returned Qty.';
                }
                field(returnedValue; Rec."Returned Value")
                {
                    Caption = 'Returned Value';
                }
                field(issuedQty; Rec."Issued Qty.")
                {
                    Caption = 'Issued Qty.';
                }
                field(issuedValue; Rec."Issued Value")
                {
                    Caption = 'Issued Value';
                }
                field(disposedQty; Rec."Disposed Qty.")
                {
                    Caption = 'Disposed Qty.';
                }
                field(disposedValue; Rec."Disposed Value")
                {
                    Caption = 'Disposed Value';
                }
                field(endingQty; Rec."Ending Qty.")
                {
                    Caption = 'Ending Qty.';
                }
                field(endingValue; Rec."Ending Value")
                {
                    Caption = 'Ending Value';
                }
                field(periodFrom; Rec."Period From")
                {
                    Caption = 'Period From';
                }
                field(periodTo; Rec."Period To")
                {
                    Caption = 'Period To';
                }
                field(dateFilter; Rec."Date Filter")
                {
                    Caption = 'Date Filter';
                }
            }
        }
    }

    var
        Loaded: Boolean;

    trigger OnFindRecord(Which: Text): Boolean
    var
        DashboardMgt: Codeunit "Store Dashboard Mgt.";
    begin
        if not Loaded then begin
            DashboardMgt.LoadMovements(Rec, Rec.GetFilter("Date Filter"));
            Loaded := true;
        end;
        exit(Rec.Find(Which));
    end;
}
