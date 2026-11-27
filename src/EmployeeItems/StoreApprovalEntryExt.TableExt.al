tableextension 60185 "Store Approval Entry Ext" extends "Approval Entry"
{
    fields
    {
        // Who approves, as an employee. Most employees have no Business Central
        // login and approve on the ESS portal, which knows them by employee
        // number. Set on ESS asset request/return approvals only.
        field(60100; "Approver Employee No."; Code[20])
        {
            Caption = 'Approver Employee No.';
            DataClassification = EndUserIdentifiableInformation;
            TableRelation = Employee;
            Editable = false;
        }
    }

    keys
    {
        // The ESS approval inbox: entries for one employee. (An extension key
        // can only use the extension's own fields, so Status is not in it.)
        key(StoreApproverEmployee; "Approver Employee No.")
        {
        }
    }
}
