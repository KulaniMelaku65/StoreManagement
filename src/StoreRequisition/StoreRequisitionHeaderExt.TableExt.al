tableextension 60111 "Store Requisition Header Ext" extends "PROC-Store Requistion Header"
{
    fields
    {
        field(60100; "Employee No."; Code[20])
        {
            Caption = 'Employee No.';
            DataClassification = EndUserIdentifiableInformation;
            TableRelation = Employee;

            trigger OnValidate()
            var
                Employee: Record Employee;
            begin
                if "Employee No." = '' then begin
                    "Employee Name" := '';
                    exit;
                end;
                Employee.Get("Employee No.");
                "Employee Name" := CopyStr(StoreEmployeeNameMgt.FullName("Employee No."), 1, MaxStrLen("Employee Name"));
                // Default only - stays editable so the item can be handed to someone
                // other than the person who requested it.
                "Assigned To" := "Employee Name";
            end;
        }
        field(60101; "Employee Name"; Text[100])
        {
            Caption = 'Employee Name';
            DataClassification = EndUserIdentifiableInformation;
            Editable = false;
        }
        field(60102; "Assigned To"; Text[100])
        {
            Caption = 'Assigned To';
            DataClassification = EndUserIdentifiableInformation;
        }
        field(60104; "Approved By"; Code[50])
        {
            Caption = 'Approved By';
            DataClassification = EndUserIdentifiableInformation;
            Editable = false;
        }
        field(60105; "Approved Date"; Date)
        {
            Caption = 'Approved Date';
            Editable = false;
        }
        field(60103; "Employee Location Code"; Code[10])
        {
            Caption = 'Employee Location';
            DataClassification = CustomerContent;
            TableRelation = Location;
        }
        // Requests raised from the ESS portal go through two approvals
        // (supervisor, then Store Manager) in Requests to Approve, instead of
        // the single "Approve for Issue" step used for requisitions raised in BC.
        field(60110; "ESS Request"; Boolean)
        {
            Caption = 'ESS Request';
            DataClassification = CustomerContent;
            Editable = false;
        }
        field(60106; "Supervisor Approved By"; Code[50])
        {
            Caption = 'Supervisor Approved By';
            DataClassification = EndUserIdentifiableInformation;
            Editable = false;
        }
        field(60107; "Supervisor Approved Date"; Date)
        {
            Caption = 'Supervisor Approved Date';
            Editable = false;
        }
        field(60108; "Rejected By"; Code[50])
        {
            Caption = 'Rejected By';
            DataClassification = EndUserIdentifiableInformation;
            Editable = false;
        }
        field(60109; "Rejection Reason"; Text[250])
        {
            Caption = 'Rejection Reason';
            DataClassification = CustomerContent;
            Editable = false;
        }
    }

    var
        StoreEmployeeNameMgt: Codeunit "Store Employee Name Mgt.";
}
