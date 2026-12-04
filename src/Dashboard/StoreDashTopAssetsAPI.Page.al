page 60190 "Store Dash. Top Assets API"
{
    // Admin dashboard, item 2: asset lines from highest to lowest value.
    // A line is one class + type + description + model on the Asset Register
    // (disposed units left out); itemCount is the number of tagged units,
    // quantity their physical count, amount their total cost (excl. VAT).
    //
    //   api/Kifiya/KifiyaGroup/v1.0/companies(<id>)/storeTopAssets?$top=50
    //   Rows come back ranked (rank 1 = highest value).
    PageType = API;
    Caption = 'Store Dashboard Top Assets';
    APIPublisher = 'Kifiya';
    APIGroup = 'KifiyaGroup';
    APIVersion = 'v1.0';
    EntityName = 'storeTopAsset';
    EntitySetName = 'storeTopAssets';
    SourceTable = "Store Dashboard Buffer";
    SourceTableTemporary = true;
    SourceTableView = sorting(Rank);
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
                field(rank; Rec.Rank)
                {
                    Caption = 'Rank';
                }
                field(classCode; Rec."Class Code")
                {
                    Caption = 'Asset Class';
                }
                field(className; Rec."Class Name")
                {
                    Caption = 'Asset Class Name';
                }
                field(typeCode; Rec."Type Code")
                {
                    Caption = 'Asset Type';
                }
                field(description; Rec.Description)
                {
                    Caption = 'Description';
                }
                field(model; Rec.Model)
                {
                    Caption = 'Model';
                }
                field(unitOfMeasure; Rec."Unit of Measure Code")
                {
                    Caption = 'Unit of Measure';
                }
                field(itemCount; Rec."Item Count")
                {
                    Caption = 'Units';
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
            DashboardMgt.LoadTopAssets(Rec);
            Loaded := true;
        end;
        exit(Rec.Find(Which));
    end;
}
