page 60192 "Store Dash. Balances API"
{
    // Admin dashboard, items 11 and 12: the asset and inventory balance pies.
    // One row per category + custody status + class, with itemCount
    // (distinct items in that class), quantity and amount (excl. VAT).
    // Total balance = all rows of a category; store balance = custodyStatus
    // InStore only.
    //
    //   api/Kifiya/KifiyaGroup/v1.0/companies(<id>)/storeBalances
    //   Asset pie:       ...?$filter=category eq 'Asset'
    //   Inventory pie:   ...?$filter=category eq 'Inventory'
    PageType = API;
    Caption = 'Store Dashboard Balances';
    APIPublisher = 'Kifiya';
    APIGroup = 'KifiyaGroup';
    APIVersion = 'v1.0';
    EntityName = 'storeBalance';
    EntitySetName = 'storeBalances';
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
                field(custodyStatus; Rec."Custody Status")
                {
                    Caption = 'Custody Status';
                }
                field(classCode; Rec."Class Code")
                {
                    Caption = 'Class';
                }
                field(className; Rec."Class Name")
                {
                    Caption = 'Class Name';
                }
                field(itemCount; Rec."Item Count")
                {
                    Caption = 'Item Count';
                }
                field(quantity; Rec.Quantity)
                {
                    Caption = 'Quantity';
                }
                field(amount; Rec.Amount)
                {
                    Caption = 'Amount';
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
            DashboardMgt.LoadBalances(Rec);
            Loaded := true;
        end;
        exit(Rec.Find(Which));
    end;
}
