page 60186 "Store Asset Requests API"
{
    // Employees request an asset from the ESS portal. Each request is a store
    // requisition for one tagged unit, status Pending Approval. It is approved
    // first by the employee's supervisor, then by a Store Manager - on the ESS
    // (inbox "assetApprovals") or, for those with a BC login, in Requests to
    // Approve - with an email at each step (see Store ESS Approval Mgt.). The
    // store keeper then posts it, and it shows under the employee's items.
    //
    //   api/Kifiya/KifiyaGroup/v1.0/companies(<id>)/assetRequests
    //
    //   Request:   POST   assetRequests
    //              {"employeeNo":"KFT0144","tagNo":"KFT-IT-LAP-0051",
    //               "reason":"Replacement for broken laptop","requiredDate":"2026-12-01"}
    //   My requests: GET  assetRequests?$filter=employeeNo eq 'KFT0144'&$orderby=requestDate desc
    //   Open ones:   GET  ...$filter=employeeNo eq 'KFT0144' and statusCode eq 'Open'
    //   Withdraw:  DELETE assetRequests(<systemId>)   (until it is fully approved)
    //
    // status: pending_supervisor, pending_store_manager, approved, issued, rejected
    // (pending_approval = a requisition raised in BC). pendingWith = who it is
    // waiting for (employee numbers where known).
    // Only requisitions with an Employee No. are listed (BC-raised ones included).
    PageType = API;
    Caption = 'Asset Requests';
    APIPublisher = 'Kifiya';
    APIGroup = 'KifiyaGroup';
    APIVersion = 'v1.0';
    EntityName = 'assetRequest';
    EntitySetName = 'assetRequests';
    SourceTable = "PROC-Store Requistion Header";
    SourceTableView = where("Employee No." = filter(<> ''));
    ODataKeyFields = SystemId;
    DelayedInsert = true;
    InsertAllowed = true;
    ModifyAllowed = false;
    DeleteAllowed = true;
    Permissions = tabledata "PROC-Store Requistion Lines" = R;

    layout
    {
        area(content)
        {
            repeater(Requests)
            {
                field(systemId; Rec.SystemId)
                {
                    Caption = 'System Id';
                    Editable = false;
                }
                field(requestNo; Rec."No.")
                {
                    Caption = 'Request No.';
                    Editable = false;
                }
                field(employeeNo; Rec."Employee No.")
                {
                    Caption = 'Employee No.';
                }
                field(employeeName; Rec."Employee Name")
                {
                    Caption = 'Employee Name';
                    Editable = false;
                }
                field(tagNo; TagNo)
                {
                    // Sent on POST. On GET, the tag on the request's line.
                    Caption = 'Tag No.';
                }
                field(description; LineDescription)
                {
                    Caption = 'Description';
                    Editable = false;
                }
                field(reason; Rec."Request Description")
                {
                    Caption = 'Reason';
                }
                field(requestDate; Rec."Request date")
                {
                    Caption = 'Request Date';
                    Editable = false;
                }
                field(requiredDate; Rec."Required Date")
                {
                    Caption = 'Required Date';
                }
                field(status; StatusText)
                {
                    Caption = 'Status';
                    Editable = false;
                }
                field(statusCode; Rec.Status)
                {
                    // BC's own value (Open, Released, Posted, Cancelled), for $filter.
                    Caption = 'Status Code';
                    Editable = false;
                }
                field(pendingWith; PendingWith)
                {
                    Caption = 'Pending With';
                    Editable = false;
                }
                field(supervisorApprovedBy; Rec."Supervisor Approved By")
                {
                    Caption = 'Supervisor Approved By';
                    Editable = false;
                }
                field(supervisorApprovedDate; Rec."Supervisor Approved Date")
                {
                    Caption = 'Supervisor Approved Date';
                    Editable = false;
                }
                field(rejectedBy; Rec."Rejected By")
                {
                    Caption = 'Rejected By';
                    Editable = false;
                }
                field(rejectionReason; Rec."Rejection Reason")
                {
                    Caption = 'Rejection Reason';
                    Editable = false;
                }
                field(approvedBy; Rec."Approved By")
                {
                    Caption = 'Approved By';
                    Editable = false;
                }
                field(approvedDate; Rec."Approved Date")
                {
                    Caption = 'Approved Date';
                    Editable = false;
                }
                field(issueDate; Rec."Issue Date")
                {
                    Caption = 'Issue Date';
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
    var
        RequisitionLine: Record "PROC-Store Requistion Lines";
    begin
        TagNo := '';
        LineDescription := '';
        RequisitionLine.SetRange("Requistion No", Rec."No.");
        if RequisitionLine.FindFirst() then begin
            TagNo := RequisitionLine."Tag No.";
            LineDescription := RequisitionLine.Description;
        end;
        StatusText := StoreESSAssetMgt.RequestStatus(Rec);
        PendingWith := StoreESSApprovalMgt.PendingWith(Rec.RecordId);
    end;

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        RequisitionHeader: Record "PROC-Store Requistion Header";
    begin
        StoreESSAssetMgt.CreateRequest(RequisitionHeader, Rec."Employee No.", TagNo, Rec."Request Description", Rec."Required Date");
        // Hand the created record back so the response carries its number and id.
        Rec := RequisitionHeader;
        FillCalculatedFields();
        exit(false);
    end;

    trigger OnDeleteRecord(): Boolean
    begin
        StoreESSAssetMgt.CancelRequest(Rec);
        exit(false);
    end;

    var
        StoreESSAssetMgt: Codeunit "Store ESS Asset Mgt.";
        TagNo: Code[30];
        LineDescription: Text[50];
        StatusText: Text;
        PendingWith: Text;
        StoreESSApprovalMgt: Codeunit "Store ESS Approval Mgt.";
}
