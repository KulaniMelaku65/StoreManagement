codeunit 60181 "Store ESS Asset Mgt."
{
    // What the ESS portal can do with assets, through the API pages:
    //   - request an available asset (Store Asset Requests API). This raises a
    //     store requisition that needs the supervisor's and then a Store
    //     Manager's approval (Store ESS Approval Mgt.); the store keeper then
    //     posts and issues it as usual.
    //   - ask to hand an asset back (Store Asset Returns API). This flags the
    //     Employee Items row and asks a store keeper to accept the return.
    //
    // The API is called by the middleware's service user, not by the employee,
    // so the employee is always the employeeNo sent in the request. The
    // middleware must only send the logged-in employee's own number.
    Permissions =
        tabledata "PROC-Store Requistion Header" = RIMD,
        tabledata "PROC-Store Requistion Lines" = RIMD,
        tabledata "Store Asset Register" = R,
        tabledata "Employee Items" = RM,
        tabledata Employee = R,
        tabledata "Approval Entry" = RIMD;

    procedure CreateRequest(var RequisitionHeader: Record "PROC-Store Requistion Header"; EmployeeNo: Code[20]; TagNo: Code[30]; Reason: Text; RequiredDate: Date)
    var
        Employee: Record Employee;
        AssetRegister: Record "Store Asset Register";
        RequisitionLine: Record "PROC-Store Requistion Lines";
    begin
        if EmployeeNo = '' then
            Error(EmployeeMissingErr);
        if not Employee.Get(EmployeeNo) then
            Error(EmployeeNotFoundErr, EmployeeNo);
        if TagNo = '' then
            Error(TagMissingErr);

        AssetRegister.SetRange("Tag No.", TagNo);
        if not AssetRegister.FindFirst() then
            Error(TagNotFoundErr, TagNo);
        if AssetRegister."Availability Status" <> AssetRegister."Availability Status"::Available then
            Error(TagNotAvailableErr, TagNo);
        AssetRegister.CalcFields("Open Request Exists");
        if AssetRegister."Open Request Exists" then
            Error(TagAlreadyRequestedErr, TagNo);

        RequisitionHeader.Init();
        RequisitionHeader."No." := '';
        RequisitionHeader.Insert(true);

        RequisitionHeader."Request date" := Today();
        if RequiredDate <> 0D then
            RequisitionHeader."Required Date" := RequiredDate
        else
            RequisitionHeader."Required Date" := Today();
        if Reason <> '' then
            RequisitionHeader."Request Description" := CopyStr(Reason, 1, MaxStrLen(RequisitionHeader."Request Description"))
        else
            RequisitionHeader."Request Description" := CopyStr(StrSubstNo(DefaultReasonTxt, AssetRegister.Description), 1, MaxStrLen(RequisitionHeader."Request Description"));
        RequisitionHeader."User ID" := CopyStr(UserId(), 1, MaxStrLen(RequisitionHeader."User ID"));
        RequisitionHeader."Staff No." := EmployeeNo;
        // The service user has no default dimensions of its own, so the
        // requisition takes the employee's.
        RequisitionHeader.Validate("Global Dimension 1 Code", Employee."Global Dimension 1 Code");
        RequisitionHeader.Validate("Shortcut Dimension 2 Code", Employee."Global Dimension 2 Code");
        RequisitionHeader.Validate("Employee No.", EmployeeNo);
        RequisitionHeader.Status := RequisitionHeader.Status::Open;
        RequisitionHeader.Modify(true);

        RequisitionLine.Init();
        RequisitionLine."Requistion No" := RequisitionHeader."No.";
        RequisitionLine.Validate("Tag No.", TagNo);
        RequisitionLine.Validate("Quantity Requested", 1);
        RequisitionLine.Insert(true);

        // Supervisor first, then a Store Manager (Requests to Approve).
        StoreESSApprovalMgt.StartRequestApproval(RequisitionHeader);
    end;

    // A request can be withdrawn until it is fully approved.
    procedure CancelRequest(var RequisitionHeader: Record "PROC-Store Requistion Header")
    var
        RequisitionLine: Record "PROC-Store Requistion Lines";
    begin
        if not (RequisitionHeader.Status in [RequisitionHeader.Status::Open, RequisitionHeader.Status::"Pending Approval"]) then
            Error(CannotCancelErr, RequisitionHeader."No.", RequestStatus(RequisitionHeader));
        StoreESSApprovalMgt.CancelRequestApproval(RequisitionHeader);
        // Fanisi only lets an Open requisition (and its lines) be deleted.
        RequisitionHeader.Status := RequisitionHeader.Status::Open;
        RequisitionHeader.Modify(false);
        RequisitionLine.SetRange("Requistion No", RequisitionHeader."No.");
        RequisitionLine.DeleteAll(true);
        RequisitionHeader.Delete(true);
    end;

    // In the portal's words:
    //   pending_supervisor     waiting for the employee's supervisor
    //   pending_store_manager  supervisor approved, waiting for a Store Manager
    //   approved               fully approved, waiting for the store keeper to issue
    //   issued                 posted - the employee has it
    //   rejected               turned down (see rejectedBy / rejectionReason)
    //   pending_approval       a requisition raised in BC, waiting for "Approve for Issue"
    procedure RequestStatus(RequisitionHeader: Record "PROC-Store Requistion Header"): Text
    begin
        case RequisitionHeader.Status of
            RequisitionHeader.Status::"Pending Approval":
                if StoreESSApprovalMgt.OpenStep(RequisitionHeader.RecordId) = 2 then
                    exit('pending_store_manager')
                else
                    exit('pending_supervisor');
            RequisitionHeader.Status::Open,
            RequisitionHeader.Status::"Pending Prepayment":
                exit('pending_approval');
            RequisitionHeader.Status::Released:
                exit('approved');
            RequisitionHeader.Status::Posted:
                exit('issued');
            RequisitionHeader.Status::Cancelled:
                exit('rejected');
        end;
    end;

    procedure SetReturnRequested(var EmployeeItem: Record "Employee Items"; Requested: Boolean; Reason: Text)
    begin
        if EmployeeItem.Returned then
            Error(AlreadyReturnedErr, EmployeeItem.Description);
        if not EmployeeItem.Allocated then
            Error(NotIssuedErr, EmployeeItem.Description);

        if Requested then begin
            if EmployeeItem."Return Requested" then begin
                // Already waiting for the store keeper: only the reason changes.
                EmployeeItem."Return Reason" := CopyStr(Reason, 1, MaxStrLen(EmployeeItem."Return Reason"));
                EmployeeItem.Modify(true);
                exit;
            end;
            EmployeeItem."Return Requested At" := CurrentDateTime();
            EmployeeItem."Return Requested" := true;
            EmployeeItem."Return Reason" := CopyStr(Reason, 1, MaxStrLen(EmployeeItem."Return Reason"));
            EmployeeItem."Return Rejected By" := '';
            EmployeeItem."Return Rejection Reason" := '';
            EmployeeItem.Modify(true);
            // A store keeper accepts it in Requests to Approve.
            StoreESSApprovalMgt.StartReturnApproval(EmployeeItem);
        end else begin
            // Withdrawn by the employee.
            EmployeeItem."Return Requested" := false;
            EmployeeItem."Return Requested At" := 0DT;
            EmployeeItem."Return Reason" := '';
            EmployeeItem.Modify(true);
            StoreESSApprovalMgt.CancelReturnApproval(EmployeeItem);
        end;
    end;

    // in_use, return_pending_store_manager, return_pending_store_keeper,
    // returned, or pending (recorded, not yet allocated).
    procedure ItemStatus(EmployeeItem: Record "Employee Items"): Text
    begin
        case true of
            EmployeeItem.Returned:
                exit('returned');
            EmployeeItem."Return Requested":
                if StoreESSApprovalMgt.OpenStep(EmployeeItem.RecordId) = 2 then
                    exit('return_pending_store_keeper')
                else
                    exit('return_pending_store_manager');
            EmployeeItem.Allocated:
                exit('in_use');
        end;
        exit('pending');
    end;

    var
        StoreESSApprovalMgt: Codeunit "Store ESS Approval Mgt.";
        EmployeeMissingErr: Label 'employeeNo is required.';
        EmployeeNotFoundErr: Label 'Employee %1 does not exist.', Comment = '%1 = employee number';
        TagMissingErr: Label 'tagNo is required: pick the asset from availableAssets.';
        TagNotFoundErr: Label 'Tag No. %1 was not found on the Asset Register.', Comment = '%1 = tag number';
        TagNotAvailableErr: Label 'Tag No. %1 is not available - it may already be issued or disposed.', Comment = '%1 = tag number';
        TagAlreadyRequestedErr: Label 'Tag No. %1 has already been requested by someone else and is waiting to be issued.', Comment = '%1 = tag number';
        DefaultReasonTxt: Label 'ESS request: %1', Comment = '%1 = asset description';
        CannotCancelErr: Label 'Request %1 cannot be withdrawn because it is already %2.', Comment = '%1 = requisition number, %2 = status';
        AlreadyReturnedErr: Label '%1 has already been returned.', Comment = '%1 = item description';
        NotIssuedErr: Label '%1 has not been issued yet, so it cannot be returned.', Comment = '%1 = item description';
}
