page 60183 "Store Employee Asset Lines API"
{
    // One entry per Employee Items row, with the Asset Register details of the
    // tagged unit. Used two ways:
    //  - nested under each employee in "Store Employee Assets API"
    //    ($expand=getEmployeeItemassets on the web service, "assets" on /api/);
    //  - on its own, published as web service "getEmployeeAssetLines", for the
    //    Asset Monitor: search and filter by asset, with the employee on the row.
    //
    //   Assets still held, by class:  getEmployeeAssetLines?$filter=returned eq false and assetClass eq 'IT'&$top=50&$count=true
    //   One employee:                 ...$filter=employeeNo eq 'KFT0144'
    //   By department:                ...$filter=department eq 'CEO-001'
    //   Free text (OR the fields):    ...$filter=contains(employeeName,'lap') or contains(tagNo,'lap') or contains(serialNo,'lap')
    //   Changed since:                ...$filter=systemModifiedAt gt 2026-11-01T00:00:00Z
    //
    // Filterable / sortable: every field except id, itemNo, status and
    // returnedOn, which are worked out per row. Filter status with
    // returned / allocated instead (in_use = returned eq false and allocated eq true).
    PageType = API;
    Caption = 'Employee Asset Lines';
    APIPublisher = 'Kifiya';
    APIGroup = 'KifiyaGroup';
    APIVersion = 'v1.0';
    EntityName = 'asset';
    EntitySetName = 'assets';
    SourceTable = "Employee Items";
    ODataKeyFields = SystemId;
    DelayedInsert = true;
    Editable = false;
    InsertAllowed = false;
    ModifyAllowed = false;
    DeleteAllowed = false;
    DataAccessIntent = ReadOnly;
    Permissions = tabledata "Store Asset Register" = R, tabledata Employee = R;

    layout
    {
        area(content)
        {
            repeater(Lines)
            {
                field(systemId; Rec.SystemId)
                {
                    Caption = 'System Id';
                }
                field(id; LineId)
                {
                    // "<Line No.>-<Tag No. or Item No.>", e.g. 20000-KFT-IT-LAP-0051.
                    Caption = 'Id';
                }
                field(employeeNo; Rec."Employee No.")
                {
                    Caption = 'Employee No.';
                }
                field(employeeName; Rec."Employee Full Name")
                {
                    Caption = 'Employee Name';
                }
                field(department; Rec."Employee Department")
                {
                    Caption = 'Department';
                }
                field(lineNo; Rec."Line No.")
                {
                    Caption = 'Line No.';
                }
                field(itemNo; ItemNo)
                {
                    // The tag for an asset, otherwise the Item No. (consumables).
                    Caption = 'Item No.';
                }
                field(tagNo; Rec."Tag No.")
                {
                    Caption = 'Tag No.';
                }
                field(description; Rec.Description)
                {
                    Caption = 'Description';
                }
                field(issuedOn; Rec."Start Date")
                {
                    Caption = 'Issued On';
                }
                field(returnedOn; ReturnedOn)
                {
                    // Empty until the item is returned.
                    Caption = 'Returned On';
                }
                field(status; Status)
                {
                    // in_use, returned, or pending (recorded but not yet allocated).
                    Caption = 'Status';
                }
                field(allocated; Rec.Allocated)
                {
                    Caption = 'Allocated';
                }
                field(returned; Rec.Returned)
                {
                    Caption = 'Returned';
                }
                field(assetClass; Rec."Asset Class")
                {
                    Caption = 'Asset Class';
                }
                field(assetType; Rec."Asset Type")
                {
                    Caption = 'Asset Type';
                }
                field(model; Rec."Asset Model")
                {
                    Caption = 'Model';
                }
                field(serialNo; Rec."Asset Serial No.")
                {
                    Caption = 'Serial No.';
                }
                field(condition; Rec."Asset Condition")
                {
                    Caption = 'Condition';
                }
                field(location; Rec."Asset Location")
                {
                    Caption = 'Location';
                }
                field(systemModifiedAt; Rec.SystemModifiedAt)
                {
                    Caption = 'Modified At';
                }
            }
        }
    }

    trigger OnAfterGetRecord()
    begin
        if Rec."Tag No." <> '' then
            ItemNo := Rec."Tag No."
        else
            ItemNo := Rec."Item No.";

        LineId := StrSubstNo(LineIdTxt, Rec."Line No.", ItemNo);

        case true of
            Rec.Returned:
                Status := 'returned';
            Rec.Allocated:
                Status := 'in_use';
            else
                Status := 'pending';
        end;

        // An API page cannot send null for a date; 0D would go out as
        // 0001-01-01. A text field that is empty until the item comes back
        // is easier for the portal to test.
        ReturnedOn := '';
        if Rec.Returned then
            // Fanisi stores Date Returned as a DateTime; the portal wants the date.
            if Rec."Date Returned" <> 0DT then
                ReturnedOn := Format(DT2Date(Rec."Date Returned"), 0, 9)
            else
                if Rec."End Date" <> 0D then
                    ReturnedOn := Format(Rec."End Date", 0, 9);
    end;

    var
        LineId: Text;
        ItemNo: Text;
        Status: Text;
        ReturnedOn: Text;
        LineIdTxt: Label '%1-%2', Locked = true;
}
