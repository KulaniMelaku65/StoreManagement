page 60191 "Store Dash. Custody API"
{
    // Admin dashboard, items 9 and 10: what is held where. One row per
    // category + custody status + location + class. Assets come from the
    // Asset Register (not disposed): InStore = Available, Issued = with an
    // employee. Inventory comes from the Inventory Register (always InStore).
    // locationGroup (FortuneWarehouse, BeherawiStore, HQ, Region,
    // FranchiseShop, Terminal, Other) comes from the words in the location's
    // code and name, unless a Dashboard Group is set on the Location Card.
    //
    //   api/Kifiya/KifiyaGroup/v1.0/companies(<id>)/storeCustodyLines
    //   Assets only:     ...?$filter=category eq 'Asset'
    //   One group:       ...?$filter=locationGroup eq 'HQ'
    PageType = API;
    Caption = 'Store Dashboard Custody';
    APIPublisher = 'Kifiya';
    APIGroup = 'KifiyaGroup';
    APIVersion = 'v1.0';
    EntityName = 'storeCustodyLine';
    EntitySetName = 'storeCustodyLines';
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
                field(locationCode; Rec."Location Code")
                {
                    Caption = 'Location Code';
                }
                field(locationName; Rec."Location Name")
                {
                    Caption = 'Location Name';
                }
                field(locationGroup; Rec."Location Group")
                {
                    Caption = 'Location Group';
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
            DashboardMgt.LoadCustody(Rec);
            Loaded := true;
        end;
        exit(Rec.Find(Which));
    end;
}
