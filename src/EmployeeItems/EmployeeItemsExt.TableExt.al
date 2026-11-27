tableextension 60112 "Employee Items Ext" extends "Employee Items"
{
    fields
    {
        field(60100; "Source Doc. No."; Code[20])
        {
            Caption = 'Source Document No.';
            DataClassification = CustomerContent;
            Editable = false;
        }
        field(60101; "Tag No."; Code[30])
        {
            Caption = 'Tag No.';
            DataClassification = CustomerContent;
            Editable = false;
            // No TableRelation: Tag Number is not the primary key of the Asset
            // Register, and Business Central refuses a built-in link to a non-key
            // field when it validates or looks it up. The checks are done in code.
        }
        // Kept for the issue/return history, so the record shows who, what, how
        // many, from where, and who approved - not just that an item was allocated.
        field(60102; "Employee Name"; Text[100])
        {
            Caption = 'Employee Name';
            DataClassification = EndUserIdentifiableInformation;
            Editable = false;
        }
        field(60103; Quantity; Decimal)
        {
            Caption = 'Quantity';
            DataClassification = CustomerContent;
            Editable = false;
            DecimalPlaces = 0 : 5;
        }
        field(60104; "Issuing Store"; Code[10])
        {
            Caption = 'Issued From';
            DataClassification = CustomerContent;
            Editable = false;
        }
        field(60105; "Approved By"; Code[50])
        {
            Caption = 'Approved By';
            DataClassification = EndUserIdentifiableInformation;
            Editable = false;
        }

        // Read-only lookups for the Employee Assets API. They are FlowFields
        // (not values worked out in the page) so the portal can $filter,
        // $select and search on them - OData can only filter real fields.
        field(60106; "Employee Full Name"; Text[100])
        {
            Caption = 'Employee Full Name';
            FieldClass = FlowField;
            CalcFormula = lookup(Employee."Full Name" where("No." = field("Employee No.")));
            Editable = false;
        }
        field(60107; "Employee Department"; Code[20])
        {
            Caption = 'Department';
            FieldClass = FlowField;
            CalcFormula = lookup(Employee."Global Dimension 2 Code" where("No." = field("Employee No.")));
            Editable = false;
        }
        field(60108; "Asset Class"; Code[10])
        {
            Caption = 'Asset Class';
            FieldClass = FlowField;
            CalcFormula = lookup("Store Asset Register".Category where("Tag No." = field("Tag No.")));
            Editable = false;
        }
        field(60109; "Asset Type"; Code[10])
        {
            Caption = 'Asset Type';
            FieldClass = FlowField;
            CalcFormula = lookup("Store Asset Register"."Type" where("Tag No." = field("Tag No.")));
            Editable = false;
        }
        field(60110; "Asset Model"; Text[100])
        {
            Caption = 'Model';
            FieldClass = FlowField;
            CalcFormula = lookup("Store Asset Register".Model where("Tag No." = field("Tag No.")));
            Editable = false;
        }
        field(60111; "Asset Serial No."; Text[50])
        {
            Caption = 'Serial No.';
            FieldClass = FlowField;
            CalcFormula = lookup("Store Asset Register"."Serial No." where("Tag No." = field("Tag No.")));
            Editable = false;
        }
        field(60112; "Asset Condition"; Enum "Store Asset Condition")
        {
            Caption = 'Condition';
            FieldClass = FlowField;
            CalcFormula = lookup("Store Asset Register".Status where("Tag No." = field("Tag No.")));
            Editable = false;
        }
        field(60113; "Asset Location"; Code[10])
        {
            Caption = 'Location';
            FieldClass = FlowField;
            CalcFormula = lookup("Store Asset Register"."Location Code" where("Tag No." = field("Tag No.")));
            Editable = false;
        }

        // Set from the ESS portal (Store Asset Returns API) when the employee
        // asks to hand the item back. Cleared when the store keeper uses
        // Return Item, or if the employee withdraws the request.
        field(60114; "Return Requested"; Boolean)
        {
            Caption = 'Return Requested';
            DataClassification = CustomerContent;
            Editable = false;
        }
        field(60115; "Return Requested At"; DateTime)
        {
            Caption = 'Return Requested At';
            DataClassification = CustomerContent;
            Editable = false;
        }
        field(60116; "Return Reason"; Text[250])
        {
            Caption = 'Return Reason';
            DataClassification = CustomerContent;
            Editable = false;
        }
        // The last time a store keeper turned a return down, and why. Cleared
        // when the employee asks again.
        field(60117; "Return Rejected By"; Code[50])
        {
            Caption = 'Return Rejected By';
            DataClassification = EndUserIdentifiableInformation;
            Editable = false;
        }
        field(60118; "Return Rejection Reason"; Text[250])
        {
            Caption = 'Return Rejection Reason';
            DataClassification = CustomerContent;
            Editable = false;
        }
    }

    keys
    {
        // For the history page, newest first.
        key(DateAllocatedKey; "Date Allocated")
        {
        }
    }
}
