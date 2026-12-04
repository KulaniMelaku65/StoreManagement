page 60189 "Store Dash. Activity API"
{
    // Admin dashboard, items 1 and 3-8: purchase orders, purchases (GRNs),
    // issues and returns, per month and department, for assets and inventory.
    // One row per activity + category + month + department, with
    // itemCount (distinct items), quantity and amount (excl. VAT).
    //
    //   api/Kifiya/KifiyaGroup/v1.0/companies(<id>)/storeActivities
    //   A period (default: the last 12 months):
    //       ...?$filter=dateFilter ge 2026-01-01 and dateFilter le 2026-12-31
    //   One chart:
    //       ...?$filter=activity eq 'Issued' and category eq 'Asset'
    //   activity: PurchaseOrder, Purchased, Issued, Returned
    //   category: Asset, Inventory
    PageType = API;
    Caption = 'Store Dashboard Activity';
    APIPublisher = 'Kifiya';
    APIGroup = 'KifiyaGroup';
    APIVersion = 'v1.0';
    EntityName = 'storeActivity';
    EntitySetName = 'storeActivities';
    SourceTable = "Store Dashboard Buffer";
    SourceTableTemporary = true;
    SourceTableView = sorting(Activity, Category, "Period Start", "Department Code");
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
                field(activity; Rec.Activity)
                {
                    Caption = 'Activity';
                }
                field(category; Rec.Category)
                {
                    Caption = 'Category';
                }
                field(periodStart; Rec."Period Start")
                {
                    Caption = 'Month Start';
                }
                field(year; Rec.Year)
                {
                    Caption = 'Year';
                }
                field(month; Rec.Month)
                {
                    Caption = 'Month';
                }
                field(periodName; Rec."Period Name")
                {
                    Caption = 'Month Name';
                }
                field(departmentCode; Rec."Department Code")
                {
                    Caption = 'Department Code';
                }
                field(departmentName; Rec."Department Name")
                {
                    Caption = 'Department Name';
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
            DashboardMgt.LoadMonthlyActivity(Rec, Rec.GetFilter("Date Filter"));
            Loaded := true;
        end;
        exit(Rec.Find(Which));
    end;
}
