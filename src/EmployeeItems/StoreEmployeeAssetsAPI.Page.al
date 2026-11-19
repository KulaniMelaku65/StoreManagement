page 60182 "Store Employee Assets API"
{
    // One JSON object per employee, with everything issued to them nested
    // under "assets" (see the "Store Employee Asset Lines API" sub-page).
    //
    // Published as web service "getEmployeeItem"; there the nested list is
    // called "getEmployeeItemassets" (on the /api/ route it is "assets").
    // The assets array only comes back when asked for with $expand.
    //
    //   One employee (key lookup):   getEmployeeItem('KFT0144')?$expand=getEmployeeItemassets
    //   Everyone holding something:  getEmployeeItem?$filter=holdingCount gt 0&$expand=getEmployeeItemassets&$top=50&$skip=0&$count=true
    //   By department:               ...$filter=department eq 'CEO-001'
    //   Name search:                 ...$filter=contains(employeeName,'Woyneab')
    //   Only items still held:       $expand=getEmployeeItemassets($filter=returned eq false)
    //
    // Filterable / sortable: employeeNo, employeeName, department,
    // holdingCount, totalCount, systemModifiedAt. To search by asset (class,
    // serial no., tag) use the asset list itself - web service
    // "getEmployeeAssetLines" (page 60183) - which also carries the employee.
    PageType = API;
    Caption = 'Employee Assets';
    APIPublisher = 'Kifiya';
    APIGroup = 'KifiyaGroup';
    APIVersion = 'v1.0';
    EntityName = 'employeeAsset';
    EntitySetName = 'employeeAssets';
    SourceTable = Employee;
    ODataKeyFields = "No.";
    DelayedInsert = true;
    Editable = false;
    InsertAllowed = false;
    ModifyAllowed = false;
    DeleteAllowed = false;
    DataAccessIntent = ReadOnly;

    layout
    {
        area(content)
        {
            repeater(Employees)
            {
                field(employeeNo; Rec."No.")
                {
                    Caption = 'Employee No.';
                }
                field(employeeName; Rec."Full Name")
                {
                    Caption = 'Employee Name';
                }
                field(department; Rec."Global Dimension 2 Code")
                {
                    Caption = 'Department';
                }
                field(departmentName; Rec."Store Department Name")
                {
                    Caption = 'Department Name';
                }
                field(holdingCount; Rec."Store Items Held")
                {
                    Caption = 'Holding Count';
                }
                field(totalCount; Rec."Store Items Total")
                {
                    Caption = 'Total Count';
                }
                field(systemModifiedAt; Rec.SystemModifiedAt)
                {
                    // Changes to the employee card only. A change to their
                    // items shows on the asset line's own systemModifiedAt.
                    Caption = 'Modified At';
                }
                part(assets; "Store Employee Asset Lines API")
                {
                    Caption = 'Assets';
                    EntityName = 'asset';
                    EntitySetName = 'assets';
                    SubPageLink = "Employee No." = field("No.");
                }
            }
        }
    }

    trigger OnAfterGetRecord()
    begin
        Rec.CalcFields("Store Items Held", "Store Items Total", "Store Department Name");
    end;
}
