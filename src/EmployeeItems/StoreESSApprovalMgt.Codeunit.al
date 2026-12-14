codeunit 60182 "Store ESS Approval Mgt."
{
    // Approvals for ESS asset requests and returns.
    //
    // They are BC Approval Entries, each also carrying the approver's employee
    // number ("Approver Employee No."). That serves both kinds of approver:
    //  - employees without a BC login approve on the ESS portal, which lists and
    //    acts on them by employee number (Store Asset Approvals API);
    //  - people who use BC see the same entries in "Requests to Approve".
    // Whoever acts first, on either side, moves the request on (events below).
    //
    // Asset request (store requisition raised from ESS, status Pending Approval):
    //   step 1  the employee's supervisor (Employee."Supervisor No.")
    //   step 2  the Store Managers: users with the STOREKEEPERMGR permission set
    //   then    Released; the store keeper issues it with Post Store Requisition.
    //   Rejected at either step -> requisition Cancelled, the tag is free again.
    //
    // Asset return (Employee Items row):
    //   step 1  the Store Managers
    //   step 2  the store keepers (users with the STOREKEEPER permission set):
    //           approving = the item is physically back. It is then marked
    //           returned and the tag is Available again.
    //   Rejected at either step -> the item stays with the employee.
    //
    // Where several people share a step (all Store Managers), each gets an
    // entry; the first to act decides and the others are cancelled. A Store
    // Manager or store keeper is matched to their employee (for the ESS) by
    // the User ID on the employee card, else by email: their user's email =
    // the employee's Company E-Mail (EmployeeNoForUser).
    //
    // Every step sends emails (Store ESS Notification Mgt.).
    Permissions =
        tabledata "Approval Entry" = RIMD,
        tabledata "Approval Comment Line" = RI,
        tabledata "PROC-Store Requistion Header" = RM,
        tabledata "PROC-Store Requistion Lines" = RM,
        tabledata "Employee Items" = RM,
        tabledata Employee = R,
        tabledata User = R,
        tabledata "Access Control" = R;

    var
        Notify: Codeunit "Store ESS Notification Mgt.";
        Context: Codeunit "Store ESS Approval Context";
        RequestApprovalCodeTxt: Label 'STORE-ASSET-REQ', Locked = true;
        ReturnApprovalCodeTxt: Label 'STORE-ASSET-RET', Locked = true;
        StoreManagerRoleTxt: Label 'STOREKEEPERMGR', Locked = true;
        StoreKeeperRoleTxt: Label 'STOREKEEPER', Locked = true;
        NoSupervisorErr: Label 'Employee %1 has no supervisor on their employee card (Supervisor No.), so the request cannot be sent for approval. Ask HR to fill it in.', Comment = '%1 = employee no.';
        SupervisorNotFoundErr: Label 'The supervisor of employee %1 (%2) does not exist as an employee.', Comment = '%1 = employee no., %2 = supervisor no.';
        NoStoreManagerErr: Label 'No user has the STOREKEEPERMGR (Store Keeper Manager) permission set in this company, so there is nobody to approve as Store Manager.';
        NoStoreKeeperErr: Label 'No user has the STOREKEEPER permission set in this company, so there is nobody to accept the returned item.';
        OwnRequestErr: Label 'You cannot approve your own request.';
        EntryNotFoundErr: Label 'Approval %1 was not found.', Comment = '%1 = entry no.';
        NotOursErr: Label 'Approval %1 is not an asset request or return approval.', Comment = '%1 = entry no.';
        NotOpenErr: Label 'Approval %1 has already been dealt with (%2).', Comment = '%1 = entry no., %2 = status';
        NotApproverErr: Label 'Employee %1 is not the approver for this request.', Comment = '%1 = employee no.';
        RequestCaptionTxt: Label 'Asset Request %1', Comment = '%1 = requisition no.';
        ReturnCaptionTxt: Label 'Asset Return %1', Comment = '%1 = tag or item';
        RequestDetailsTxt: Label '%1 - %2 (%3). Step %4 of 2: %5. Reason: %6', Comment = '%1 = employee, %2 = asset, %3 = tag, %4 = step, %5 = step name, %6 = reason';
        ReturnDetailsTxt: Label '%1 is returning %2 (%3). Step %4 of 2: %5. Reason: %6', Comment = '%1 = employee, %2 = item, %3 = tag, %4 = step, %5 = step name, %6 = reason';
        SupervisorStepTxt: Label 'supervisor';
        StoreManagerStepTxt: Label 'Store Manager';
        StoreKeeperStepTxt: Label 'store keeper - accept the item';

    // ================= Asset requests =================

    // Called right after the ESS request has been created.
    procedure StartRequestApproval(var RequisitionHeader: Record "PROC-Store Requistion Header")
    var
        Employee: Record Employee;
        Supervisor: Record Employee;
    begin
        Employee.Get(RequisitionHeader."Employee No.");
        if Employee."Supervisor No." = '' then
            Error(NoSupervisorErr, Employee."No.");
        if not Supervisor.Get(Employee."Supervisor No.") then
            Error(SupervisorNotFoundErr, Employee."No.", Employee."Supervisor No.");
        // Fail now rather than after the supervisor has approved.
        if StoreApprovers(StoreManagerRoleTxt, '').Count() = 0 then
            Error(NoStoreManagerErr);

        RequisitionHeader."ESS Request" := true;
        RequisitionHeader.Status := RequisitionHeader.Status::"Pending Approval";
        RequisitionHeader.Modify(true);

        CreateEntry(RequisitionHeader.RecordId, RequisitionHeader."No.", RequestApprovalCodeTxt, 1,
            Supervisor."User ID", Supervisor."No.", Employee);

        Notify.RequestSubmitted(RequisitionHeader, Supervisor."Full Name", SupervisorEmail(Employee, Supervisor));
    end;

    // The employee withdraws the request on ESS.
    procedure CancelRequestApproval(RequisitionHeader: Record "PROC-Store Requistion Header")
    begin
        CancelOpenEntries(RequisitionHeader.RecordId, 0);
    end;

    local procedure SupervisorApproved(var ApprovalEntry: Record "Approval Entry")
    var
        RequisitionHeader: Record "PROC-Store Requistion Header";
        Employee: Record Employee;
        Managers: Dictionary of [Text, Text];
        Emails: Text;
    begin
        if not GetRequisition(ApprovalEntry, RequisitionHeader) then
            exit;
        RequisitionHeader."Supervisor Approved By" := ApproverRef(ApprovalEntry);
        RequisitionHeader."Supervisor Approved Date" := Today();
        RequisitionHeader.Modify(true);

        Employee.Get(RequisitionHeader."Employee No.");
        Emails := CreateStepEntries(RequisitionHeader.RecordId, RequisitionHeader."No.", RequestApprovalCodeTxt, 2, StoreManagerRoleTxt, Employee, Managers);
        if Emails = '#NONE' then
            Error(NoStoreManagerErr);
        Notify.RequestToStoreManagers(RequisitionHeader, ApproverName(ApprovalEntry), Managers);
    end;

    local procedure StoreManagerApprovedRequest(var ApprovalEntry: Record "Approval Entry")
    var
        RequisitionHeader: Record "PROC-Store Requistion Header";
        KeeperEmails: Text;
    begin
        if not GetRequisition(ApprovalEntry, RequisitionHeader) then
            exit;
        RequisitionHeader.Status := RequisitionHeader.Status::Released;
        RequisitionHeader."Approved By" := ApproverRef(ApprovalEntry);
        RequisitionHeader."Approved Date" := Today();
        RequisitionHeader.Modify(true);

        KeeperEmails := StoreUserEmails(StoreKeeperRoleTxt);
        Notify.RequestApproved(RequisitionHeader, ApproverName(ApprovalEntry), KeeperEmails);
    end;

    local procedure RequestRejected(var ApprovalEntry: Record "Approval Entry")
    var
        RequisitionHeader: Record "PROC-Store Requistion Header";
        RequisitionLine: Record "PROC-Store Requistion Lines";
    begin
        if not GetRequisition(ApprovalEntry, RequisitionHeader) then
            exit;
        RequisitionHeader.Status := RequisitionHeader.Status::Cancelled;
        RequisitionHeader."Rejected By" := ApproverRef(ApprovalEntry);
        RequisitionHeader."Rejection Reason" := CopyStr(RejectionReason(ApprovalEntry), 1, MaxStrLen(RequisitionHeader."Rejection Reason"));
        RequisitionHeader.Modify(false);

        // Frees the tag for someone else (see "Open Request Exists").
        RequisitionLine.SetRange("Requistion No", RequisitionHeader."No.");
        RequisitionLine.ModifyAll("Request Status", RequisitionLine."Request Status"::Closed, false);

        Notify.RequestRejected(RequisitionHeader, ApproverName(ApprovalEntry));
    end;

    // ================= Asset returns =================

    procedure StartReturnApproval(var EmployeeItem: Record "Employee Items")
    var
        Employee: Record Employee;
        Managers: Dictionary of [Text, Text];
        Emails: Text;
    begin
        Employee.Get(EmployeeItem."Employee No.");
        CancelOpenEntries(EmployeeItem.RecordId, 0);
        Emails := CreateStepEntries(EmployeeItem.RecordId, ReturnDocumentNo(EmployeeItem), ReturnApprovalCodeTxt, 1, StoreManagerRoleTxt, Employee, Managers);
        if Emails = '#NONE' then
            Error(NoStoreManagerErr);
        Notify.ReturnSubmitted(EmployeeItem, Managers);
    end;

    // The employee withdrew the return, or the store keeper took the item
    // back another way (Return Item on Employee Items, an asset transfer).
    procedure CancelReturnApproval(EmployeeItem: Record "Employee Items")
    begin
        CancelOpenEntries(EmployeeItem.RecordId, 0);
    end;

    local procedure StoreManagerApprovedReturn(var ApprovalEntry: Record "Approval Entry")
    var
        EmployeeItem: Record "Employee Items";
        Employee: Record Employee;
        Keepers: Dictionary of [Text, Text];
        Emails: Text;
    begin
        if not GetEmployeeItem(ApprovalEntry, EmployeeItem) then
            exit;
        Employee.Get(EmployeeItem."Employee No.");
        Emails := CreateStepEntries(EmployeeItem.RecordId, ReturnDocumentNo(EmployeeItem), ReturnApprovalCodeTxt, 2, StoreKeeperRoleTxt, Employee, Keepers);
        if Emails = '#NONE' then
            Error(NoStoreKeeperErr);
        Notify.ReturnApprovedByManager(EmployeeItem, ApproverName(ApprovalEntry), Emails);
    end;

    local procedure ReturnAccepted(var ApprovalEntry: Record "Approval Entry")
    var
        EmployeeItem: Record "Employee Items";
        StoreAssetReturnMgt: Codeunit "Store Asset Return Mgt.";
    begin
        if not GetEmployeeItem(ApprovalEntry, EmployeeItem) then
            exit;
        if EmployeeItem.Returned then
            exit;
        if EmployeeItem."End Date" = 0D then
            EmployeeItem.Validate("End Date", Today());
        EmployeeItem."Return Requested" := false;
        EmployeeItem.ReturnItem();
        StoreAssetReturnMgt.MarkTagReturned(EmployeeItem."Tag No.");
        Notify.ReturnAccepted(EmployeeItem, ApproverName(ApprovalEntry));
    end;

    local procedure ReturnRejected(var ApprovalEntry: Record "Approval Entry")
    var
        EmployeeItem: Record "Employee Items";
    begin
        if not GetEmployeeItem(ApprovalEntry, EmployeeItem) then
            exit;
        EmployeeItem."Return Requested" := false;
        EmployeeItem."Return Rejected By" := ApproverRef(ApprovalEntry);
        EmployeeItem."Return Rejection Reason" := CopyStr(RejectionReason(ApprovalEntry), 1, MaxStrLen(EmployeeItem."Return Rejection Reason"));
        EmployeeItem.Modify(true);
        Notify.ReturnRejected(EmployeeItem, ApproverName(ApprovalEntry));
    end;

    // ================= Acting from the ESS portal =================

    // Approve or reject one entry for the employee logged in on the ESS.
    // Goes through BC's own Approvals Mgmt., so it behaves exactly like
    // approving in Requests to Approve.
    procedure ActFromESS(EntryNo: Integer; ActingEmployeeNo: Code[20]; Approve: Boolean; Reason: Text)
    var
        ApprovalEntry: Record "Approval Entry";
        CommentLine: Record "Approval Comment Line";
        ApprovalsMgmt: Codeunit "Approvals Mgmt.";
    begin
        if not ApprovalEntry.Get(EntryNo) then
            Error(EntryNotFoundErr, EntryNo);
        if not IsOurs(ApprovalEntry) then
            Error(NotOursErr, EntryNo);
        if ApprovalEntry.Status <> ApprovalEntry.Status::Open then
            Error(NotOpenErr, EntryNo, ApprovalEntry.Status);
        if (ActingEmployeeNo = '') or (ApprovalEntry."Approver Employee No." <> ActingEmployeeNo) then
            Error(NotApproverErr, ActingEmployeeNo);

        if (not Approve) and (Reason <> '') then begin
            // Also visible in BC (Comments on the approval entry).
            CommentLine.Init();
            CommentLine."Entry No." := CommentLine.GetLastEntryNo() + 1;
            CommentLine."Table ID" := ApprovalEntry."Table ID";
            CommentLine."Document Type" := ApprovalEntry."Document Type";
            CommentLine."Document No." := ApprovalEntry."Document No.";
            CommentLine."Record ID to Approve" := ApprovalEntry."Record ID to Approve";
            CommentLine."User ID" := CopyStr(UserId(), 1, MaxStrLen(CommentLine."User ID"));
            CommentLine."Date and Time" := CurrentDateTime();
            CommentLine.Comment := CopyStr(Reason, 1, MaxStrLen(CommentLine.Comment));
            CommentLine.Insert(false);
        end;

        Context.Start(EntryNo, ActingEmployeeNo, Reason);
        ApprovalEntry.SetRecFilter();
        if Approve then
            ApprovalsMgmt.ApproveApprovalRequests(ApprovalEntry)
        else
            ApprovalsMgmt.RejectApprovalRequests(ApprovalEntry);
        Context.Stop();
    end;

    // ================= Status for the API =================

    // 1 or 2 = the step waiting, 0 = none open.
    procedure OpenStep(RecId: RecordId): Integer
    var
        ApprovalEntry: Record "Approval Entry";
    begin
        ApprovalEntry.SetRange("Table ID", RecId.TableNo);
        ApprovalEntry.SetRange("Record ID to Approve", RecId);
        ApprovalEntry.SetRange(Status, ApprovalEntry.Status::Open);
        if ApprovalEntry.FindFirst() then
            exit(ApprovalEntry."Sequence No.");
        exit(0);
    end;

    // Who it is waiting for, as employee numbers where known, e.g. "KFT0028".
    procedure PendingWith(RecId: RecordId): Text
    var
        ApprovalEntry: Record "Approval Entry";
        Result: Text;
    begin
        ApprovalEntry.SetRange("Table ID", RecId.TableNo);
        ApprovalEntry.SetRange("Record ID to Approve", RecId);
        ApprovalEntry.SetRange(Status, ApprovalEntry.Status::Open);
        if ApprovalEntry.FindSet() then
            repeat
                if Result <> '' then
                    Result += ', ';
                Result += ApproverRef(ApprovalEntry);
            until ApprovalEntry.Next() = 0;
        exit(Result);
    end;

    procedure IsOurs(ApprovalEntry: Record "Approval Entry"): Boolean
    begin
        exit(ApprovalEntry."Approval Code" in [RequestApprovalCodeTxt, ReturnApprovalCodeTxt]);
    end;

    procedure IsReturn(ApprovalEntry: Record "Approval Entry"): Boolean
    begin
        exit(ApprovalEntry."Approval Code" = ReturnApprovalCodeTxt);
    end;

    // supervisor, store_manager or store_keeper.
    procedure StepCode(ApprovalEntry: Record "Approval Entry"): Text
    begin
        if ApprovalEntry."Approval Code" = RequestApprovalCodeTxt then begin
            if ApprovalEntry."Sequence No." = 1 then
                exit('supervisor');
            exit('store_manager');
        end;
        if ApprovalEntry."Sequence No." = 1 then
            exit('store_manager');
        exit('store_keeper');
    end;

    // What the entry is about, for the ESS inbox and BC's Requests to Approve.
    procedure GetSubject(ApprovalEntry: Record "Approval Entry"; var EmployeeNo: Code[20]; var EmployeeName: Text; var Description: Text; var TagNo: Code[30]; var Reason: Text)
    var
        RequisitionHeader: Record "PROC-Store Requistion Header";
        RequisitionLine: Record "PROC-Store Requistion Lines";
        EmployeeItem: Record "Employee Items";
    begin
        Clear(EmployeeNo);
        Clear(EmployeeName);
        Clear(Description);
        Clear(TagNo);
        Clear(Reason);
        if GetRequisition(ApprovalEntry, RequisitionHeader) then begin
            EmployeeNo := RequisitionHeader."Employee No.";
            EmployeeName := RequisitionHeader."Employee Name";
            Reason := RequisitionHeader."Request Description";
            RequisitionLine.SetRange("Requistion No", RequisitionHeader."No.");
            if RequisitionLine.FindFirst() then begin
                Description := RequisitionLine.Description;
                TagNo := RequisitionLine."Tag No.";
            end;
        end else
            if GetEmployeeItem(ApprovalEntry, EmployeeItem) then begin
                EmployeeItem.CalcFields("Employee Full Name");
                EmployeeNo := EmployeeItem."Employee No.";
                EmployeeName := EmployeeItem."Employee Full Name";
                Description := EmployeeItem.Description;
                TagNo := EmployeeItem."Tag No.";
                Reason := EmployeeItem."Return Reason";
            end;
    end;

    // ================= Approval events =================

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Approvals Mgmt.", 'OnApproveApprovalRequest', '', false, false)]
    local procedure OnApproveApprovalRequest(var ApprovalEntry: Record "Approval Entry")
    begin
        if not IsOurs(ApprovalEntry) then
            exit;
        CheckNotOwn(ApprovalEntry);
        CancelOpenEntries(ApprovalEntry."Record ID to Approve", ApprovalEntry."Entry No.");
        case true of
            (ApprovalEntry."Approval Code" = RequestApprovalCodeTxt) and (ApprovalEntry."Sequence No." = 1):
                SupervisorApproved(ApprovalEntry);
            ApprovalEntry."Approval Code" = RequestApprovalCodeTxt:
                StoreManagerApprovedRequest(ApprovalEntry);
            ApprovalEntry."Sequence No." = 1:
                StoreManagerApprovedReturn(ApprovalEntry);
            else
                ReturnAccepted(ApprovalEntry);
        end;
    end;

    // After the entry is Rejected, so a comment typed in BC's rejection dialog
    // is already saved and can go in the email.
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Approvals Mgmt.", 'OnAfterRejectSelectedApprovalRequest', '', false, false)]
    local procedure OnAfterRejectSelectedApprovalRequest(var ApprovalEntry: Record "Approval Entry")
    begin
        if not IsOurs(ApprovalEntry) then
            exit;
        CancelOpenEntries(ApprovalEntry."Record ID to Approve", ApprovalEntry."Entry No.");
        if ApprovalEntry."Approval Code" = RequestApprovalCodeTxt then
            RequestRejected(ApprovalEntry)
        else
            ReturnRejected(ApprovalEntry);
    end;

    // The ESS service user acts on behalf of the named approver, for the one
    // entry ActFromESS was called for - no Approval Administrator needed.
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Approvals Mgmt.", 'OnBeforeCheckUserAsApprovalAdministrator', '', false, false)]
    local procedure OnBeforeCheckUserAsApprovalAdministrator(ApprovalEntry: Record "Approval Entry"; var IsHandled: Boolean)
    begin
        if IsOurs(ApprovalEntry) and Context.IsActiveFor(ApprovalEntry."Entry No.") then
            IsHandled := true;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Approval Entry", 'OnBeforeRecordCaption', '', false, false)]
    local procedure OnBeforeRecordCaption(var ApprovalEntry: Record "Approval Entry"; var Result: Text; var IsHandled: Boolean)
    var
        EmployeeNo: Code[20];
        EmployeeName: Text;
        Description: Text;
        TagNo: Code[30];
        Reason: Text;
    begin
        if not IsOurs(ApprovalEntry) then
            exit;
        if IsReturn(ApprovalEntry) then begin
            GetSubject(ApprovalEntry, EmployeeNo, EmployeeName, Description, TagNo, Reason);
            if TagNo <> '' then
                Result := StrSubstNo(ReturnCaptionTxt, TagNo)
            else
                Result := StrSubstNo(ReturnCaptionTxt, ApprovalEntry."Document No.");
        end else
            Result := StrSubstNo(RequestCaptionTxt, ApprovalEntry."Document No.");
        IsHandled := true;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Approval Entry", 'OnBeforeRecordDetails', '', false, false)]
    local procedure OnBeforeRecordDetails(var ApprovalEntry: Record "Approval Entry"; var Details: Text; var IsHandled: Boolean)
    var
        EmployeeNo: Code[20];
        EmployeeName: Text;
        Description: Text;
        TagNo: Code[30];
        Reason: Text;
        DetailsTxt: Text;
    begin
        if not IsOurs(ApprovalEntry) then
            exit;
        GetSubject(ApprovalEntry, EmployeeNo, EmployeeName, Description, TagNo, Reason);
        DetailsTxt := RequestDetailsTxt;
        if IsReturn(ApprovalEntry) then
            DetailsTxt := ReturnDetailsTxt;
        Details := StrSubstNo(DetailsTxt, EmployeeName, Description, TagNo, ApprovalEntry."Sequence No.", StepName(ApprovalEntry), Reason);
        IsHandled := true;
    end;

    // "Open Record" on Requests to Approve.
    [EventSubscriber(ObjectType::Table, Database::"Approval Entry", 'OnBeforeShowRecord', '', false, false)]
    local procedure OnBeforeShowRecord(var ApprovalEntry: Record "Approval Entry"; var IsHandled: Boolean)
    var
        RequisitionHeader: Record "PROC-Store Requistion Header";
        EmployeeItem: Record "Employee Items";
    begin
        if not IsOurs(ApprovalEntry) then
            exit;
        if GetRequisition(ApprovalEntry, RequisitionHeader) then begin
            RequisitionHeader.SetRecFilter();
            Page.Run(Page::"PROC-Store Req. Header (B)", RequisitionHeader);
            IsHandled := true;
        end else
            if GetEmployeeItem(ApprovalEntry, EmployeeItem) then begin
                EmployeeItem.SetRecFilter();
                Page.Run(Page::"Employee Items", EmployeeItem);
                IsHandled := true;
            end;
    end;

    // ================= Helpers =================

    // Nobody approves their own request or return, on the ESS or in BC.
    local procedure CheckNotOwn(ApprovalEntry: Record "Approval Entry")
    var
        Requester: Record Employee;
        EmployeeNo: Code[20];
        EmployeeName: Text;
        Description: Text;
        TagNo: Code[30];
        Reason: Text;
    begin
        GetSubject(ApprovalEntry, EmployeeNo, EmployeeName, Description, TagNo, Reason);
        if EmployeeNo = '' then
            exit;
        if ApprovalEntry."Approver Employee No." = EmployeeNo then
            Error(OwnRequestErr);
        if Context.GetActingEmployeeNo() = EmployeeNo then
            Error(OwnRequestErr);
        if Requester.Get(EmployeeNo) and (Requester."User ID" <> '') and (Requester."User ID" = UserId()) then
            Error(OwnRequestErr);
    end;

    // One entry per user with the permission set (except the requester).
    // Returns their email addresses, or '#NONE' if nobody holds the set.
    // Recipients: filled with each approver's email address -> full name.
    local procedure CreateStepEntries(RecId: RecordId; DocumentNo: Text; ApprovalCode: Code[20]; SequenceNo: Integer; RoleId: Code[20]; Requester: Record Employee; var Recipients: Dictionary of [Text, Text]) Emails: Text
    var
        Approvers: Dictionary of [Code[50], Code[20]];
        UserName: Code[50];
        Address: Text;
        Created: Boolean;
    begin
        Clear(Recipients);
        Approvers := StoreApprovers(RoleId, Requester."User ID");
        foreach UserName in Approvers.Keys() do
            if Approvers.Get(UserName) <> Requester."No." then begin
                CreateEntry(RecId, DocumentNo, ApprovalCode, SequenceNo, UserName, Approvers.Get(UserName), Requester);
                Address := Notify.UserEmail(UserName);
                AddAddress(Emails, Address);
                if (Address <> '') and not Recipients.ContainsKey(Address) then
                    Recipients.Add(Address, PersonName(Approvers.Get(UserName), UserName));
                Created := true;
            end;
        if not Created then
            exit('#NONE');
    end;

    local procedure CreateEntry(RecId: RecordId; DocumentNo: Text; ApprovalCode: Code[20]; SequenceNo: Integer; ApproverUser: Code[50]; ApproverEmployeeNo: Code[20]; Requester: Record Employee)
    var
        ApprovalEntry: Record "Approval Entry";
    begin
        ApprovalEntry.Init();
        ApprovalEntry."Entry No." := 0;
        ApprovalEntry."Table ID" := RecId.TableNo;
        ApprovalEntry."Document Type" := ApprovalEntry."Document Type"::" ";
        ApprovalEntry."Document No." := CopyStr(DocumentNo, 1, MaxStrLen(ApprovalEntry."Document No."));
        ApprovalEntry."Record ID to Approve" := RecId;
        ApprovalEntry."Approval Code" := ApprovalCode;
        ApprovalEntry."Sequence No." := SequenceNo;
        ApprovalEntry."Approval Type" := ApprovalEntry."Approval Type"::Approver;
        // Sender: the requester's BC user if they have one, else their employee no.
        if Requester."User ID" <> '' then
            ApprovalEntry."Sender ID" := Requester."User ID"
        else
            ApprovalEntry."Sender ID" := Requester."No.";
        // Approver: their BC user (so it also shows in Requests to Approve),
        // else their employee no. (ESS only).
        if ApproverUser <> '' then
            ApprovalEntry."Approver ID" := ApproverUser
        else
            ApprovalEntry."Approver ID" := ApproverEmployeeNo;
        ApprovalEntry."Approver Employee No." := ApproverEmployeeNo;
        ApprovalEntry.Status := ApprovalEntry.Status::Open;
        ApprovalEntry."Date-Time Sent for Approval" := CurrentDateTime();
        ApprovalEntry."Last Date-Time Modified" := CurrentDateTime();
        ApprovalEntry."Last Modified By User ID" := CopyStr(UserId(), 1, MaxStrLen(ApprovalEntry."Last Modified By User ID"));
        ApprovalEntry."Due Date" := Today();
        ApprovalEntry.Insert(true);
    end;

    // Cancels every open entry for the record except KeepEntryNo (0 = all).
    local procedure CancelOpenEntries(RecId: RecordId; KeepEntryNo: Integer)
    var
        ApprovalEntry: Record "Approval Entry";
    begin
        ApprovalEntry.SetRange("Table ID", RecId.TableNo);
        ApprovalEntry.SetRange("Record ID to Approve", RecId);
        ApprovalEntry.SetFilter(Status, '%1|%2', ApprovalEntry.Status::Created, ApprovalEntry.Status::Open);
        if KeepEntryNo <> 0 then
            ApprovalEntry.SetFilter("Entry No.", '<>%1', KeepEntryNo);
        if ApprovalEntry.FindSet(true) then
            repeat
                ApprovalEntry.Validate(Status, ApprovalEntry.Status::Canceled);
                ApprovalEntry.Modify(true);
            until ApprovalEntry.Next() = 0;
    end;

    // Enabled users holding the permission set in this company (or in all
    // companies), except ExceptUser, mapped to their employee no. (blank if
    // no employee can be matched - they can then only approve in BC).
    local procedure StoreApprovers(RoleId: Code[20]; ExceptUser: Code[50]) Result: Dictionary of [Code[50], Code[20]]
    var
        AccessControl: Record "Access Control";
        User: Record User;
        UserName: Code[50];
    begin
        AccessControl.SetRange("Role ID", RoleId);
        AccessControl.SetFilter("Company Name", '%1|%2', '', CompanyName());
        if AccessControl.FindSet() then
            repeat
                if User.Get(AccessControl."User Security ID") then
                    if User.State = User.State::Enabled then begin
                        UserName := CopyStr(User."User Name", 1, MaxStrLen(UserName));
                        if (UserName <> ExceptUser) and not Result.ContainsKey(UserName) then
                            Result.Add(UserName, EmployeeNoForUser(User));
                    end;
            until AccessControl.Next() = 0;
    end;

    // Which employee a BC user is:
    //   1. the employee card whose User ID is this user, else
    //   2. the employee whose Company E-Mail is the user's email - the E-Mail
    //      on User Setup, the Contact Email or the Authentication Email on the
    //      user card (not case-sensitive).
    local procedure EmployeeNoForUser(User: Record User): Code[20]
    var
        Employee: Record Employee;
        UserSetup: Record "User Setup";
        Emails: List of [Text];
        Email: Text;
    begin
        Employee.SetRange("User ID", User."User Name");
        if Employee.FindFirst() then
            exit(Employee."No.");

        if UserSetup.Get(User."User Name") then
            Emails.Add(UserSetup."E-Mail");
        Emails.Add(User."Contact Email");
        Emails.Add(User."Authentication Email");
        foreach Email in Emails do begin
            Email := DelChr(Email, '<>', ' ');
            if Email <> '' then begin
                Employee.Reset();
                Employee.SetFilter("Company E-Mail", '@%1', Email);
                if Employee.FindFirst() then
                    exit(Employee."No.");
            end;
        end;
        exit('');
    end;

    local procedure StoreUserEmails(RoleId: Code[20]) Emails: Text
    var
        UserName: Code[50];
    begin
        foreach UserName in StoreApprovers(RoleId, '').Keys() do
            AddAddress(Emails, Notify.UserEmail(UserName));
    end;

    local procedure StepName(ApprovalEntry: Record "Approval Entry"): Text
    begin
        case StepCode(ApprovalEntry) of
            'supervisor':
                exit(SupervisorStepTxt);
            'store_manager':
                exit(StoreManagerStepTxt);
        end;
        exit(StoreKeeperStepTxt);
    end;

    // Stored on the request: the approver's employee no., else BC user.
    local procedure ApproverRef(ApprovalEntry: Record "Approval Entry"): Code[50]
    begin
        if ApprovalEntry."Approver Employee No." <> '' then
            exit(ApprovalEntry."Approver Employee No.");
        exit(ApprovalEntry."Approver ID");
    end;

    // For emails: the approver's full name (never the bare BC user ID when
    // the user card or a linked employee has a name).
    local procedure ApproverName(ApprovalEntry: Record "Approval Entry"): Text
    begin
        exit(PersonName(ApprovalEntry."Approver Employee No.", ApprovalEntry."Approver ID"));
    end;

    // The employee's full name, else the BC user's full name.
    local procedure PersonName(EmployeeNo: Code[20]; UserName: Code[50]): Text
    var
        Employee: Record Employee;
    begin
        if EmployeeNo <> '' then
            if Employee.Get(EmployeeNo) then
                if Employee."Full Name" <> '' then
                    exit(Employee."Full Name");
        exit(Notify.UserFullName(UserName));
    end;

    local procedure SupervisorEmail(Employee: Record Employee; Supervisor: Record Employee): Text
    begin
        if Notify.EmployeeEmail(Supervisor."No.") <> '' then
            exit(Notify.EmployeeEmail(Supervisor."No."));
        if Employee."Supervisor Email" <> '' then
            exit(Employee."Supervisor Email");
        exit(Notify.UserEmail(Supervisor."User ID"));
    end;

    // The reason given on the ESS (full text), else the latest comment saved
    // against the record since it was sent (BC's rejection dialog).
    local procedure RejectionReason(ApprovalEntry: Record "Approval Entry"): Text
    var
        CommentLine: Record "Approval Comment Line";
    begin
        if Context.IsActiveFor(ApprovalEntry."Entry No.") then
            exit(Context.GetReason());
        CommentLine.SetRange("Table ID", ApprovalEntry."Table ID");
        CommentLine.SetRange("Record ID to Approve", ApprovalEntry."Record ID to Approve");
        CommentLine.SetFilter("Date and Time", '>=%1', ApprovalEntry."Date-Time Sent for Approval");
        if CommentLine.FindLast() then
            exit(CommentLine.Comment);
        exit('');
    end;

    local procedure GetRequisition(ApprovalEntry: Record "Approval Entry"; var RequisitionHeader: Record "PROC-Store Requistion Header"): Boolean
    var
        RecRef: RecordRef;
    begin
        if ApprovalEntry."Table ID" <> Database::"PROC-Store Requistion Header" then
            exit(false);
        if not RecRef.Get(ApprovalEntry."Record ID to Approve") then
            exit(false);
        RecRef.SetTable(RequisitionHeader);
        exit(true);
    end;

    local procedure GetEmployeeItem(ApprovalEntry: Record "Approval Entry"; var EmployeeItem: Record "Employee Items"): Boolean
    var
        RecRef: RecordRef;
    begin
        if ApprovalEntry."Table ID" <> Database::"Employee Items" then
            exit(false);
        if not RecRef.Get(ApprovalEntry."Record ID to Approve") then
            exit(false);
        RecRef.SetTable(EmployeeItem);
        exit(true);
    end;

    // Document No. on a return's approval entry: "<employee>-<line>", e.g. KFT1459-60000.
    local procedure ReturnDocumentNo(EmployeeItem: Record "Employee Items"): Text
    begin
        exit(StrSubstNo('%1-%2', EmployeeItem."Employee No.", EmployeeItem."Line No."));
    end;

    local procedure AddAddress(var Addresses: Text; Address: Text)
    begin
        if Address = '' then
            exit;
        if Addresses <> '' then
            Addresses += ';';
        Addresses += Address;
    end;
}
