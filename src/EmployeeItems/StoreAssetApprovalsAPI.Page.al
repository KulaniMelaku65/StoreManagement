page 60188 "Store Asset Approvals API"
{
    // The ESS approval inbox for asset requests and returns, by employee
    // number - for supervisors and Store Managers who approve on the ESS
    // portal (most have no Business Central login). The same entries show in
    // BC's Requests to Approve for those who do; whoever acts first decides.
    //
    //   api/Kifiya/KifiyaGroup/v1.0/companies(<id>)/assetApprovals
    //
    //   My inbox:  GET   assetApprovals?$filter=approverEmployeeNo eq 'KFT0028' and status eq 'Open'&$orderby=sentAt desc
    //   History:   GET   assetApprovals?$filter=approverEmployeeNo eq 'KFT0028' and status ne 'Open'
    //   Approve:   PATCH assetApprovals(<systemId>)   header If-Match: *
    //              {"decision":"approve","actingEmployeeNo":"KFT0028"}
    //   Reject:    PATCH assetApprovals(<systemId>)
    //              {"decision":"reject","actingEmployeeNo":"KFT0028","reason":"Not needed for this role"}
    //
    // actingEmployeeNo must be the logged-in employee and must match
    // approverEmployeeNo, or the call is refused.
    //
    // requestType: asset_request | asset_return
    // step:        supervisor | store_manager | store_keeper
    // status:      Open | Approved | Rejected | Canceled (another approver acted first, or withdrawn)
    PageType = API;
    Caption = 'Asset Approvals';
    APIPublisher = 'Kifiya';
    APIGroup = 'KifiyaGroup';
    APIVersion = 'v1.0';
    EntityName = 'assetApproval';
    EntitySetName = 'assetApprovals';
    SourceTable = "Approval Entry";
    SourceTableView = sorting("Approver Employee No.") where("Approval Code" = filter('STORE-ASSET-REQ|STORE-ASSET-RET'));
    ODataKeyFields = SystemId;
    DelayedInsert = true;
    InsertAllowed = false;
    ModifyAllowed = true;
    DeleteAllowed = false;
    Permissions = tabledata "Approval Entry" = R;

    layout
    {
        area(content)
        {
            repeater(Entries)
            {
                field(systemId; Rec.SystemId)
                {
                    Caption = 'System Id';
                    Editable = false;
                }
                field(entryNo; Rec."Entry No.")
                {
                    Caption = 'Entry No.';
                    Editable = false;
                }
                field(requestType; RequestType)
                {
                    Caption = 'Request Type';
                    Editable = false;
                }
                field(step; StepText)
                {
                    Caption = 'Step';
                    Editable = false;
                }
                field(documentNo; Rec."Document No.")
                {
                    // The requisition no. (ST0010) for a request; <employee>-<line> for a return.
                    Caption = 'Document No.';
                    Editable = false;
                }
                field(approverEmployeeNo; Rec."Approver Employee No.")
                {
                    Caption = 'Approver Employee No.';
                    Editable = false;
                }
                field(approverId; Rec."Approver ID")
                {
                    Caption = 'Approver ID';
                    Editable = false;
                }
                field(status; Rec.Status)
                {
                    Caption = 'Status';
                    Editable = false;
                }
                field(sentAt; Rec."Date-Time Sent for Approval")
                {
                    Caption = 'Sent At';
                    Editable = false;
                }
                field(lastModifiedAt; Rec."Last Date-Time Modified")
                {
                    Caption = 'Last Modified At';
                    Editable = false;
                }
                field(employeeNo; EmployeeNo)
                {
                    // Who is requesting / returning.
                    Caption = 'Employee No.';
                    Editable = false;
                }
                field(employeeName; EmployeeName)
                {
                    Caption = 'Employee Name';
                    Editable = false;
                }
                field(description; Description)
                {
                    Caption = 'Description';
                    Editable = false;
                }
                field(tagNo; TagNo)
                {
                    Caption = 'Tag No.';
                    Editable = false;
                }
                field(reason; Reason)
                {
                    // Why the employee is requesting / returning it.
                    Caption = 'Reason';
                    Editable = false;
                }
                field(decision; Decision)
                {
                    // Write only: approve | reject.
                    Caption = 'Decision';
                }
                field(actingEmployeeNo; ActingEmployeeNo)
                {
                    // Write only: the employee logged in on the ESS.
                    Caption = 'Acting Employee No.';
                }
                field(rejectionReason; RejectionReason)
                {
                    // Write only, with decision = reject. Goes in the email to the employee.
                    Caption = 'Rejection Reason';
                }
            }
        }
    }

    trigger OnAfterGetRecord()
    begin
        FillCalculatedFields();
    end;

    trigger OnModifyRecord(): Boolean
    var
        EntryNo: Integer;
    begin
        EntryNo := Rec."Entry No.";
        case LowerCase(DelChr(Decision, '<>', ' ')) of
            'approve', 'approved':
                StoreESSApprovalMgt.ActFromESS(EntryNo, ActingEmployeeNo, true, '');
            'reject', 'rejected':
                StoreESSApprovalMgt.ActFromESS(EntryNo, ActingEmployeeNo, false, RejectionReason);
            else
                Error(DecisionErr);
        end;
        Rec.Get(EntryNo);
        FillCalculatedFields();
        exit(false);
    end;

    local procedure FillCalculatedFields()
    begin
        if StoreESSApprovalMgt.IsReturn(Rec) then
            RequestType := 'asset_return'
        else
            RequestType := 'asset_request';
        StepText := StoreESSApprovalMgt.StepCode(Rec);
        StoreESSApprovalMgt.GetSubject(Rec, EmployeeNo, EmployeeName, Description, TagNo, Reason);
        Decision := '';
        ActingEmployeeNo := '';
        RejectionReason := '';
    end;

    var
        StoreESSApprovalMgt: Codeunit "Store ESS Approval Mgt.";
        RequestType: Text;
        StepText: Text;
        EmployeeNo: Code[20];
        EmployeeName: Text;
        Description: Text;
        TagNo: Code[30];
        Reason: Text;
        Decision: Text[20];
        ActingEmployeeNo: Code[20];
        RejectionReason: Text[250];
        DecisionErr: Label 'decision must be "approve" or "reject".';
}
