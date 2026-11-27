page 60187 "Store Asset Returns API"
{
    // Employees ask to hand an asset back from the ESS portal. This flags the
    // Employee Items row as "Return Requested" and starts two approvals (see
    // Store ESS Approval Mgt.), with emails:
    //   1. a Store Manager approves (ESS inbox "assetApprovals" or BC's
    //      Requests to Approve);
    //   2. a store keeper accepts the item when it is physically back
    //      (Requests to Approve, or Return Item on Employee Items). It is then
    //      marked returned and the tag is Available again.
    // Rejected at either step, it stays with the employee (returnRejectedBy /
    // returnRejectionReason say why).
    //
    //   api/Kifiya/KifiyaGroup/v1.0/companies(<id>)/assetReturns
    //
    //   What I hold:     GET   assetReturns?$filter=employeeNo eq 'KFT0144' and returned eq false
    //   Ask to return:   PATCH assetReturns(<systemId>)   header If-Match: *
    //                    {"returnRequested":true,"returnReason":"Leaving the project"}
    //   Withdraw:        PATCH assetReturns(<systemId>)   {"returnRequested":false}
    //
    // systemId is the same as on getEmployeeAssetLines, so either list can be used.
    // status: in_use, return_pending_store_manager, return_pending_store_keeper, returned.
    // pendingWith = who it is waiting for (employee numbers where known).
    PageType = API;
    Caption = 'Asset Returns';
    APIPublisher = 'Kifiya';
    APIGroup = 'KifiyaGroup';
    APIVersion = 'v1.0';
    EntityName = 'assetReturn';
    EntitySetName = 'assetReturns';
    SourceTable = "Employee Items";
    SourceTableView = where(Allocated = const(true));
    ODataKeyFields = SystemId;
    DelayedInsert = true;
    InsertAllowed = false;
    ModifyAllowed = true;
    DeleteAllowed = false;

    layout
    {
        area(content)
        {
            repeater(Lines)
            {
                field(systemId; Rec.SystemId)
                {
                    Caption = 'System Id';
                    Editable = false;
                }
                field(employeeNo; Rec."Employee No.")
                {
                    Caption = 'Employee No.';
                    Editable = false;
                }
                field(employeeName; Rec."Employee Full Name")
                {
                    Caption = 'Employee Name';
                    Editable = false;
                }
                field(lineNo; Rec."Line No.")
                {
                    Caption = 'Line No.';
                    Editable = false;
                }
                field(tagNo; Rec."Tag No.")
                {
                    Caption = 'Tag No.';
                    Editable = false;
                }
                field(description; Rec.Description)
                {
                    Caption = 'Description';
                    Editable = false;
                }
                field(serialNo; Rec."Asset Serial No.")
                {
                    Caption = 'Serial No.';
                    Editable = false;
                }
                field(issuedOn; Rec."Start Date")
                {
                    Caption = 'Issued On';
                    Editable = false;
                }
                field(returnRequested; ReturnRequested)
                {
                    Caption = 'Return Requested';
                }
                field(returnReason; ReturnReason)
                {
                    Caption = 'Return Reason';
                }
                field(returnRequestedAt; Rec."Return Requested At")
                {
                    Caption = 'Return Requested At';
                    Editable = false;
                }
                field(pendingWith; PendingWith)
                {
                    Caption = 'Pending With';
                    Editable = false;
                }
                field(returnRejectedBy; Rec."Return Rejected By")
                {
                    Caption = 'Return Rejected By';
                    Editable = false;
                }
                field(returnRejectionReason; Rec."Return Rejection Reason")
                {
                    Caption = 'Return Rejection Reason';
                    Editable = false;
                }
                field(returned; Rec.Returned)
                {
                    Caption = 'Returned';
                    Editable = false;
                }
                field(status; StatusText)
                {
                    Caption = 'Status';
                    Editable = false;
                }
                field(systemModifiedAt; Rec.SystemModifiedAt)
                {
                    Caption = 'Modified At';
                    Editable = false;
                }
            }
        }
    }

    trigger OnAfterGetRecord()
    begin
        FillCalculatedFields();
    end;

    local procedure FillCalculatedFields()
    begin
        ReturnRequested := Rec."Return Requested";
        ReturnReason := Rec."Return Reason";
        StatusText := StoreESSAssetMgt.ItemStatus(Rec);
        PendingWith := '';
        if Rec."Return Requested" then
            PendingWith := StoreESSApprovalMgt.PendingWith(Rec.RecordId);
    end;

    trigger OnModifyRecord(): Boolean
    var
        EmployeeItem: Record "Employee Items";
    begin
        // Go through the codeunit rather than writing the fields directly, so the
        // checks (still held, not already returned) always run.
        EmployeeItem.Get(Rec."Employee No.", Rec."Line No.");
        StoreESSAssetMgt.SetReturnRequested(EmployeeItem, ReturnRequested, ReturnReason);
        Rec := EmployeeItem;
        Rec.CalcFields("Employee Full Name", "Asset Serial No.");
        FillCalculatedFields();
        exit(false);
    end;

    var
        StoreESSAssetMgt: Codeunit "Store ESS Asset Mgt.";
        ReturnRequested: Boolean;
        ReturnReason: Text[250];
        StatusText: Text;
        PendingWith: Text;
        StoreESSApprovalMgt: Codeunit "Store ESS Approval Mgt.";
}
