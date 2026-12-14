codeunit 60183 "Store ESS Notification Mgt."
{
    // Emails for ESS asset requests and returns.
    //
    // The wording of each email is on the Notification Setup FIN page, one
    // Notification Type per email ("Asset Request - ..." / "Asset Return - ..."),
    // in Notification Notes - the same place as Fanisi's own notifications.
    // Untick Send Notification to stop that email. Default wording is created
    // on install/upgrade, or the first time an email is needed. The subject
    // line is fixed, as for Fanisi's notifications.
    //
    // The same placeholders work in every template (see PlaceholderGuide):
    //   %1 Document No.   %2 Employee No.   %3 Employee Name   %4 Asset
    //   %5 Tag No.        %6 Employee's reason                 %7 Needed by
    //   %8 Supervisor / Store Manager / store keeper of this step
    //   %9 Rejection reason
    //   %10 Name of the person the email is addressed to (each Store Manager
    //       gets their own email, so "Dear %10," greets them by name)
    //   %11 Link to the ESS portal approvals inbox (emails to approvers)
    //   %12 Employee's department: name and code, e.g. "Finance (FIN-001)"
    //       (the employee's Global Dimension 2)
    // Plain text is fine: line breaks are kept. HTML can be used too.
    // Templates saved before %10 / %11 / %12 existed still get the manager's
    // name, the link and the department: see AddNameAndLink.
    //
    // Emails are queued (sent in the background by the email module), so an
    // approval never waits on, or fails because of, the mail server; nothing
    // is sent - and nothing fails - when a person has no email address.
    // Sent and failed emails: Sent Emails / Email Outbox.
    //
    // Addresses: an employee's Company E-Mail (else E-Mail); a BC user's
    // E-Mail on User Setup, else the Company E-Mail of the employee linked to
    // that user, else the user's Contact / Authentication Email.
    Permissions =
        tabledata Employee = R,
        tabledata "Dimension Value" = R,
        tabledata User = R,
        tabledata "User Setup" = R,
        tabledata "Notification Setup FIN" = RIM;

    procedure EmployeeEmail(EmployeeNo: Code[20]): Text
    var
        Employee: Record Employee;
    begin
        if not Employee.Get(EmployeeNo) then
            exit('');
        if Employee."Company E-Mail" <> '' then
            exit(Employee."Company E-Mail");
        exit(Employee."E-Mail");
    end;

    procedure UserEmail(UserName: Code[50]): Text
    var
        UserSetup: Record "User Setup";
        Employee: Record Employee;
        User: Record User;
    begin
        if UserName = '' then
            exit('');
        if UserSetup.Get(UserName) then
            if UserSetup."E-Mail" <> '' then
                exit(UserSetup."E-Mail");
        Employee.SetRange("User ID", UserName);
        if Employee.FindFirst() then
            if EmployeeEmail(Employee."No.") <> '' then
                exit(EmployeeEmail(Employee."No."));
        User.SetRange("User Name", UserName);
        if User.FindFirst() then begin
            if User."Contact Email" <> '' then
                exit(User."Contact Email");
            exit(User."Authentication Email");
        end;
        exit('');
    end;

    // A BC user's full name, for emails: the Full Name on the user card,
    // else the employee linked to the user, else the user name itself.
    procedure UserFullName(UserName: Code[50]): Text
    var
        User: Record User;
        Employee: Record Employee;
    begin
        if UserName = '' then
            exit('');
        User.SetRange("User Name", UserName);
        if User.FindFirst() then
            if User."Full Name" <> '' then
                exit(User."Full Name");
        Employee.SetRange("User ID", UserName);
        if Employee.FindFirst() then
            if Employee."Full Name" <> '' then
                exit(Employee."Full Name");
        exit(UserName);
    end;

    // ================= Requests =================

    procedure RequestSubmitted(RequisitionHeader: Record "PROC-Store Requistion Header"; SupervisorName: Text; SupervisorEmail: Text)
    begin
        SendRequest(NotifType::"Asset Request - To Supervisor", SupervisorEmail, ReqToApproveSubjectTxt, RequisitionHeader, SupervisorName, SupervisorName);
        SendRequest(NotifType::"Asset Request - Submitted", EmployeeEmail(RequisitionHeader."Employee No."), ReqStatusSubjectTxt, RequisitionHeader, SupervisorName, '');
    end;

    // Managers: email address -> full name. Each Store Manager gets their own
    // email, addressed to them by name.
    procedure RequestToStoreManagers(RequisitionHeader: Record "PROC-Store Requistion Header"; SupervisorName: Text; Managers: Dictionary of [Text, Text])
    var
        Address: Text;
    begin
        foreach Address in Managers.Keys() do
            SendRequest(NotifType::"Asset Request - To Store Manager", Address, ReqToApproveSubjectTxt, RequisitionHeader, SupervisorName, Managers.Get(Address));
        SendRequest(NotifType::"Asset Request - Supervisor Approved", EmployeeEmail(RequisitionHeader."Employee No."), ReqStatusSubjectTxt, RequisitionHeader, SupervisorName, '');
    end;

    procedure RequestApproved(RequisitionHeader: Record "PROC-Store Requistion Header"; ManagerName: Text; StoreKeeperEmails: Text)
    begin
        SendRequest(NotifType::"Asset Request - Approved", EmployeeEmail(RequisitionHeader."Employee No."), ReqStatusSubjectTxt, RequisitionHeader, ManagerName, '');
        SendRequest(NotifType::"Asset Request - Ready to Issue", StoreKeeperEmails, ReqToIssueSubjectTxt, RequisitionHeader, ManagerName, '');
    end;

    procedure RequestRejected(RequisitionHeader: Record "PROC-Store Requistion Header"; RejectedByName: Text)
    begin
        SendRequest(NotifType::"Asset Request - Rejected", EmployeeEmail(RequisitionHeader."Employee No."), ReqStatusSubjectTxt, RequisitionHeader, RejectedByName, '');
    end;

    procedure RequestIssued(RequisitionHeader: Record "PROC-Store Requistion Header")
    begin
        SendRequest(NotifType::"Asset Request - Issued", EmployeeEmail(RequisitionHeader."Employee No."), ReqStatusSubjectTxt, RequisitionHeader, '', '');
    end;

    // ================= Returns =================

    // Managers: email address -> full name, as for RequestToStoreManagers.
    procedure ReturnSubmitted(EmployeeItem: Record "Employee Items"; Managers: Dictionary of [Text, Text])
    var
        Address: Text;
    begin
        foreach Address in Managers.Keys() do
            SendReturn(NotifType::"Asset Return - To Store Manager", Address, RetToApproveSubjectTxt, EmployeeItem, '', Managers.Get(Address));
        SendReturn(NotifType::"Asset Return - Submitted", EmployeeEmail(EmployeeItem."Employee No."), RetStatusSubjectTxt, EmployeeItem, '', '');
    end;

    procedure ReturnApprovedByManager(EmployeeItem: Record "Employee Items"; ManagerName: Text; StoreKeeperEmails: Text)
    begin
        SendReturn(NotifType::"Asset Return - To Store Keeper", StoreKeeperEmails, RetToAcceptSubjectTxt, EmployeeItem, ManagerName, '');
        SendReturn(NotifType::"Asset Return - Manager Approved", EmployeeEmail(EmployeeItem."Employee No."), RetStatusSubjectTxt, EmployeeItem, ManagerName, '');
    end;

    procedure ReturnAccepted(EmployeeItem: Record "Employee Items"; AcceptedByName: Text)
    begin
        SendReturn(NotifType::"Asset Return - Received", EmployeeEmail(EmployeeItem."Employee No."), RetStatusSubjectTxt, EmployeeItem, AcceptedByName, '');
    end;

    procedure ReturnRejected(EmployeeItem: Record "Employee Items"; RejectedByName: Text)
    begin
        SendReturn(NotifType::"Asset Return - Rejected", EmployeeEmail(EmployeeItem."Employee No."), RetStatusSubjectTxt, EmployeeItem, RejectedByName, '');
    end;

    // ================= Notification Setup =================

    procedure IsAssetType(NotificationType: Enum "Notification Type FIN"): Boolean
    begin
        exit(NotificationType.AsInteger() in [60100 .. 60199]);
    end;

    // Shown in the Tooltip box on the Notification Setup FIN card.
    procedure PlaceholderGuide(NotificationType: Enum "Notification Type FIN"): Text[300]
    begin
        // Two parts: the placeholder list must not itself go through StrSubstNo.
        exit(CopyStr(StrSubstNo(SentToGuideTxt, Recipient(NotificationType)) + ' ' + PlaceholderListTxt, 1, 300));
    end;

    // Creates any missing asset templates with the default wording. Existing
    // ones are left as they are.
    procedure InitTemplates()
    var
        NotificationType: Enum "Notification Type FIN";
        Ordinal: Integer;
    begin
        foreach Ordinal in Enum::"Notification Type FIN".Ordinals() do begin
            NotificationType := Enum::"Notification Type FIN".FromInteger(Ordinal);
            if IsAssetType(NotificationType) then
                EnsureTemplate(NotificationType);
        end;
    end;

    local procedure EnsureTemplate(NotificationType: Enum "Notification Type FIN")
    var
        NotificationSetup: Record "Notification Setup FIN";
        Notes: BigText;
        OutStr: OutStream;
    begin
        if NotificationSetup.Get(NotificationType) then
            exit;
        NotificationSetup.Init();
        NotificationSetup."Notification Type" := NotificationType;
        NotificationSetup."Send Notification" := true;
        NotificationSetup.Tooltip := PlaceholderGuide(NotificationType);
        NotificationSetup."Notification Notes".CreateOutStream(OutStr);
        Notes.AddText(DefaultTemplate(NotificationType).Replace('\', CRLF()));
        Notes.Write(OutStr);
        NotificationSetup.Insert();
    end;

    // The template text, or '' when the email is switched off.
    local procedure Template(NotificationType: Enum "Notification Type FIN"): Text
    var
        NotificationSetup: Record "Notification Setup FIN";
        Notes: BigText;
        InStr: InStream;
    begin
        EnsureTemplate(NotificationType);
        NotificationSetup.Get(NotificationType);
        if not NotificationSetup."Send Notification" then
            exit('');
        NotificationSetup.CalcFields("Notification Notes");
        NotificationSetup."Notification Notes".CreateInStream(InStr);
        Notes.Read(InStr);
        exit(Format(Notes));
    end;

    local procedure DefaultTemplate(NotificationType: Enum "Notification Type FIN"): Text
    begin
        case NotificationType of
            NotifType::"Asset Request - To Supervisor":
                exit(DefReqToSupervisorTxt);
            NotifType::"Asset Request - Submitted":
                exit(DefReqSubmittedTxt);
            NotifType::"Asset Request - To Store Manager":
                exit(DefReqToManagerTxt);
            NotifType::"Asset Request - Supervisor Approved":
                exit(DefReqSupervisorApprovedTxt);
            NotifType::"Asset Request - Approved":
                exit(DefReqApprovedTxt);
            NotifType::"Asset Request - Ready to Issue":
                exit(DefReqReadyToIssueTxt);
            NotifType::"Asset Request - Rejected":
                exit(DefReqRejectedTxt);
            NotifType::"Asset Request - Issued":
                exit(DefReqIssuedTxt);
            NotifType::"Asset Return - To Store Manager":
                exit(DefRetToManagerTxt);
            NotifType::"Asset Return - Submitted":
                exit(DefRetSubmittedTxt);
            NotifType::"Asset Return - To Store Keeper":
                exit(DefRetToKeeperTxt);
            NotifType::"Asset Return - Manager Approved":
                exit(DefRetManagerApprovedTxt);
            NotifType::"Asset Return - Received":
                exit(DefRetReceivedTxt);
            NotifType::"Asset Return - Rejected":
                exit(DefRetRejectedTxt);
        end;
        exit('');
    end;

    local procedure Recipient(NotificationType: Enum "Notification Type FIN"): Text
    begin
        case NotificationType of
            NotifType::"Asset Request - To Supervisor":
                exit(ToSupervisorTxt);
            NotifType::"Asset Request - To Store Manager", NotifType::"Asset Return - To Store Manager":
                exit(ToManagersTxt);
            NotifType::"Asset Request - Ready to Issue", NotifType::"Asset Return - To Store Keeper":
                exit(ToKeepersTxt);
        end;
        exit(ToEmployeeTxt);
    end;

    // ================= Sending =================

    local procedure SendRequest(NotificationType: Enum "Notification Type FIN"; Recipients: Text; SubjectTxt: Text; RequisitionHeader: Record "PROC-Store Requistion Header"; StepPerson: Text; RecipientName: Text)
    var
        RequisitionLine: Record "PROC-Store Requistion Lines";
    begin
        RequisitionLine.SetRange("Requistion No", RequisitionHeader."No.");
        if RequisitionLine.FindFirst() then;
        Send(NotificationType, Recipients,
            StrSubstNo(SubjectTxt, RequisitionHeader."No.", RequisitionHeader."Employee Name", StatusWord(NotificationType)),
            RequisitionHeader."No.", RequisitionHeader."Employee No.", RequisitionHeader."Employee Name",
            RequisitionLine.Description, RequisitionLine."Tag No.", RequisitionHeader."Request Description",
            Format(RequisitionHeader."Required Date"), StepPerson, RequisitionHeader."Rejection Reason", RecipientName);
    end;

    local procedure SendReturn(NotificationType: Enum "Notification Type FIN"; Recipients: Text; SubjectTxt: Text; EmployeeItem: Record "Employee Items"; StepPerson: Text; RecipientName: Text)
    var
        Item: Text;
    begin
        EmployeeItem.CalcFields("Employee Full Name");
        Item := EmployeeItem.Description;
        if EmployeeItem."Tag No." <> '' then
            Item := StrSubstNo(ItemWithTagTxt, EmployeeItem.Description, EmployeeItem."Tag No.");
        Send(NotificationType, Recipients,
            StrSubstNo(SubjectTxt, Item, EmployeeItem."Employee Full Name", StatusWord(NotificationType)),
            StrSubstNo(ReturnDocNoTxt, EmployeeItem."Employee No.", EmployeeItem."Line No."), EmployeeItem."Employee No.",
            EmployeeItem."Employee Full Name", EmployeeItem.Description, EmployeeItem."Tag No.", EmployeeItem."Return Reason",
            '', StepPerson, EmployeeItem."Return Rejection Reason", RecipientName);
    end;

    // Recipients: one address or several separated by ';'. Bad or empty
    // addresses are skipped. RecipientName (%10) is the person the email is
    // addressed to, when it goes to one person.
    local procedure Send(NotificationType: Enum "Notification Type FIN"; Recipients: Text; Subject: Text; P1: Text; P2: Text; P3: Text; P4: Text; P5: Text; P6: Text; P7: Text; P8: Text; P9: Text; RecipientName: Text)
    var
        TempEmailAccount: Record "Email Account" temporary;
        EmailScenario: Codeunit "Email Scenario";
        EmailMessage: Codeunit "Email Message";
        Email: Codeunit Email;
        ToList: List of [Text];
        Address: Text;
        Body: Text;
    begin
        foreach Address in Recipients.Split(';') do begin
            Address := DelChr(Address, '<>', ' ');
            if (Address <> '') and not ToList.Contains(Address) then
                if IsValidAddress(Address) then
                    ToList.Add(Address);
        end;
        if ToList.Count() = 0 then
            exit;
        Body := Template(NotificationType);
        if Body = '' then
            exit;
        if not EmailScenario.GetEmailAccount(Enum::"Email Scenario"::"Store Asset Approvals", TempEmailAccount) then
            exit;

        Body := AddNameAndLink(NotificationType, Body, RecipientName);
        Body := StrSubstNo(Body, Html(P1), Html(P2), Html(P3), Html(P4), Html(P5), Html(P6), Html(P7), Html(P8), Html(OrNone(P9)),
            Html(GreetingName(NotificationType, RecipientName)), StrSubstNo(ApprovalsLinkTxt, ApprovalsInboxUrlTxt),
            Html(EmployeeDepartment(CopyStr(P2, 1, 20))));
        // A plain-text template keeps its line breaks.
        if not (Body.Contains('<p') or Body.Contains('<br') or Body.Contains('<div') or Body.Contains('<table')) then
            Body := Body.Replace(CRLF(), '<br>').Replace(LF(), '<br>');

        EmailMessage.Create(ToList, Subject, Body, true);
        Email.Enqueue(EmailMessage, Enum::"Email Scenario"::"Store Asset Approvals");
    end;

    // Templates saved before %10 / %11 existed (the wording is kept on the
    // Notification Setup FIN page, so a new default does not reach them):
    //  - "Dear Store Manager," becomes "Dear <the manager's name>,";
    //  - emails to the supervisor (department head) and the Store Managers
    //    get a "Department: %12" line: above the "Asset:" line if there is
    //    one, else as a last line;
    //  - emails asking someone to approve get the approvals inbox link (%11):
    //    on the words "ESS portal" if the text has them, else as a last line.
    local procedure AddNameAndLink(NotificationType: Enum "Notification Type FIN"; Body: Text; RecipientName: Text): Text
    begin
        if (RecipientName <> '') and not Body.Contains('%10') then
            Body := Body.Replace(DearStoreManagerTxt, DearNameTxt);
        if IsDepartmentEmail(NotificationType) and not Body.Contains('%12') then
            if Body.Contains(AssetLineTxt) then
                Body := Body.Replace(AssetLineTxt, DepartmentLineTxt + CRLF() + AssetLineTxt)
            else
                Body := Body + CRLF() + DepartmentLineTxt;
        if IsApproverEmail(NotificationType) and not Body.Contains('%11') then
            if Body.Contains(OnTheESSPortalTxt) then
                Body := Body.Replace(OnTheESSPortalTxt, OnTheLinkTxt)
            else
                Body := Body + CRLF() + CRLF() + OpenApprovalsTxt;
        exit(Body);
    end;

    // The emails that ask the reader to approve, reject or accept something.
    local procedure IsApproverEmail(NotificationType: Enum "Notification Type FIN"): Boolean
    begin
        exit(NotificationType in [NotifType::"Asset Request - To Supervisor", NotifType::"Asset Request - To Store Manager",
            NotifType::"Asset Return - To Store Manager", NotifType::"Asset Return - To Store Keeper"]);
    end;

    // The emails to the supervisor (department head) and the Store Managers.
    local procedure IsDepartmentEmail(NotificationType: Enum "Notification Type FIN"): Boolean
    begin
        exit(NotificationType in [NotifType::"Asset Request - To Supervisor", NotifType::"Asset Request - To Store Manager",
            NotifType::"Asset Return - To Store Manager"]);
    end;

    // %12: the employee's department (Global Dimension 2) as "Name (Code)";
    // the code alone when the dimension value has no name.
    local procedure EmployeeDepartment(EmployeeNo: Code[20]): Text
    var
        Employee: Record Employee;
        DimensionValue: Record "Dimension Value";
    begin
        if not Employee.Get(EmployeeNo) then
            exit(NotSetTxt);
        if Employee."Global Dimension 2 Code" = '' then
            exit(NotSetTxt);
        DimensionValue.SetRange("Global Dimension No.", 2);
        DimensionValue.SetRange(Code, Employee."Global Dimension 2 Code");
        if DimensionValue.FindFirst() then
            if DimensionValue.Name <> '' then
                exit(StrSubstNo(DepartmentTxt, DimensionValue.Name, Employee."Global Dimension 2 Code"));
        exit(Employee."Global Dimension 2 Code");
    end;

    // %10: the person's name, else what the email has always said.
    local procedure GreetingName(NotificationType: Enum "Notification Type FIN"; RecipientName: Text): Text
    begin
        if RecipientName <> '' then
            exit(RecipientName);
        case NotificationType of
            NotifType::"Asset Request - To Supervisor":
                exit(SupervisorWordTxt);
            NotifType::"Asset Request - To Store Manager", NotifType::"Asset Return - To Store Manager":
                exit(StoreManagerWordTxt);
            NotifType::"Asset Request - Ready to Issue", NotifType::"Asset Return - To Store Keeper":
                exit(StoreKeeperWordTxt);
        end;
        exit('');
    end;

    local procedure StatusWord(NotificationType: Enum "Notification Type FIN"): Text
    begin
        case NotificationType of
            NotifType::"Asset Request - Submitted":
                exit(SentToSupervisorTxt);
            NotifType::"Asset Request - Supervisor Approved":
                exit(SupervisorApprovedTxt);
            NotifType::"Asset Request - Approved", NotifType::"Asset Return - Manager Approved":
                exit(ApprovedTxt);
            NotifType::"Asset Request - Rejected", NotifType::"Asset Return - Rejected":
                exit(RejectedTxt);
            NotifType::"Asset Request - Issued":
                exit(IssuedTxt);
            NotifType::"Asset Return - Submitted":
                exit(SentToManagerTxt);
            NotifType::"Asset Return - Received":
                exit(ReceivedTxt);
        end;
        exit('');
    end;

    local procedure OrNone(Value: Text): Text
    begin
        if Value = '' then
            exit(NoneTxt);
        exit(Value);
    end;

    local procedure Html(Value: Text): Text
    begin
        Value := Value.Replace('&', '&amp;');
        Value := Value.Replace('<', '&lt;');
        exit(Value.Replace('>', '&gt;'));
    end;

    local procedure CRLF(): Text
    var
        Chars: Text[2];
    begin
        Chars[1] := 13;
        Chars[2] := 10;
        exit(Chars);
    end;

    local procedure LF(): Text
    var
        Chars: Text[1];
    begin
        Chars[1] := 10;
        exit(Chars);
    end;

    [TryFunction]
    local procedure TryCheckAddress(Address: Text)
    var
        MailManagement: Codeunit "Mail Management";
    begin
        MailManagement.CheckValidEmailAddress(Address);
    end;

    local procedure IsValidAddress(Address: Text): Boolean
    begin
        exit(TryCheckAddress(Address));
    end;

    var
        NotifType: Enum "Notification Type FIN";
        ItemWithTagTxt: Label '%1 (%2)', Locked = true;
        ReturnDocNoTxt: Label '%1-%2', Locked = true;
        NoneTxt: Label '(none given)';
        NotSetTxt: Label '(not set)';
        DepartmentTxt: Label '%1 (%2)', Locked = true;
        AssetLineTxt: Label 'Asset: %4', Locked = true;
        DepartmentLineTxt: Label 'Department: %12', Locked = true;
        SentToGuideTxt: Label 'E-Mail sent to %1.', Comment = '%1 = who receives it';
        PlaceholderListTxt: Label 'Placeholders: %1 Document No., %2 Employee No., %3 Employee Name, %4 Asset, %5 Tag No., %6 Reason, %7 Needed by, %8 Person of this step, %9 Rejection reason, %10 Recipient name, %11 ESS approvals link, %12 Department', Locked = true;
        // The ESS portal's approvals inbox, asset tab: linked from every email
        // that asks someone to approve (%11).
        ApprovalsInboxUrlTxt: Label 'https://essportal.kifiya.dev/approvals/inbox?tab=assets', Locked = true;
        ApprovalsLinkTxt: Label '<a href="%1">ESS portal</a>', Locked = true;
        DearStoreManagerTxt: Label 'Dear Store Manager,', Locked = true;
        DearNameTxt: Label 'Dear %10,', Locked = true;
        OnTheESSPortalTxt: Label 'on the ESS portal', Locked = true;
        OnTheLinkTxt: Label 'on the %11', Locked = true;
        OpenApprovalsTxt: Label 'Open your approvals on the %11.';
        SupervisorWordTxt: Label 'Supervisor';
        StoreManagerWordTxt: Label 'Store Manager';
        StoreKeeperWordTxt: Label 'Store Keeper';
        ToSupervisorTxt: Label 'the employee''s supervisor';
        ToManagersTxt: Label 'the Store Managers';
        ToKeepersTxt: Label 'the store keepers';
        ToEmployeeTxt: Label 'the employee';
        // Subjects (fixed, like Fanisi's): %1 = request no. / item, %2 = employee name, %3 = status.
        ReqToApproveSubjectTxt: Label 'Asset request %1 from %2 needs your approval', Comment = '%1 = request no., %2 = employee name';
        ReqStatusSubjectTxt: Label 'Your asset request %1: %3', Comment = '%1 = request no., %3 = status';
        ReqToIssueSubjectTxt: Label 'Asset request %1 for %2 is approved - ready to issue', Comment = '%1 = request no., %2 = employee name';
        RetToApproveSubjectTxt: Label 'Return of %1 by %2 needs your approval', Comment = '%1 = item, %2 = employee name';
        RetToAcceptSubjectTxt: Label 'Return of %1 by %2 is approved - please receive the item', Comment = '%1 = item, %2 = employee name';
        RetStatusSubjectTxt: Label 'Your return of %1: %3', Comment = '%1 = item, %3 = status';
        SentToSupervisorTxt: Label 'sent to your supervisor';
        SentToManagerTxt: Label 'sent to the Store Manager';
        SupervisorApprovedTxt: Label 'approved by your supervisor';
        ApprovedTxt: Label 'approved';
        RejectedTxt: Label 'rejected';
        IssuedTxt: Label 'issued';
        ReceivedTxt: Label 'received by the store';
        // Default wording for Notification Setup FIN. '\' = new line.
        DefReqToSupervisorTxt: Label 'Dear %10,\\%3 (%2) has requested an asset from the store and needs your approval.\\Request: %1\Department: %12\Asset: %4 (%5)\Reason: %6\Needed by: %7\\Please approve or reject it on the %11.\\Regards,\Kifiya Admin Team';
        DefReqSubmittedTxt: Label 'Dear %3,\\Your asset request %1 has been sent to your supervisor (%8) for approval.\\Asset: %4 (%5)\Reason: %6\Needed by: %7\\You will receive an email at each step.\\Regards,\Kifiya Admin Team';
        DefReqToManagerTxt: Label 'Dear %10,\\The asset request %1 from %3 (%2) has been approved by their supervisor (%8) and now needs your approval.\\Department: %12\Asset: %4 (%5)\Reason: %6\Needed by: %7\\Please approve or reject it on the %11 or in Business Central under Requests to Approve.\\Regards,\Kifiya Admin Team';
        DefReqSupervisorApprovedTxt: Label 'Dear %3,\\Your supervisor (%8) has approved your asset request %1. It is now with the Store Manager for approval.\\Asset: %4 (%5)\\Regards,\Kifiya Admin Team';
        DefReqApprovedTxt: Label 'Dear %3,\\Your asset request %1 has been approved by the Store Manager (%8). The store will issue the asset to you.\\Asset: %4 (%5)\\Regards,\Kifiya Admin Team';
        DefReqReadyToIssueTxt: Label 'Dear Store Keeper,\\The asset request %1 from %3 (%2) is fully approved (Store Manager: %8). Please issue it and post the store requisition in Business Central.\\Asset: %4 (%5)\Needed by: %7\\Regards,\Kifiya Admin Team';
        DefReqRejectedTxt: Label 'Dear %3,\\Your asset request %1 has been rejected by %8.\\Asset: %4 (%5)\Reason for rejection: %9\\Regards,\Kifiya Admin Team';
        DefReqIssuedTxt: Label 'Dear %3,\\The asset you requested (request %1) has been issued to you. You can see it under your items on the ESS portal.\\Asset: %4 (%5)\\Regards,\Kifiya Admin Team';
        DefRetToManagerTxt: Label 'Dear %10,\\%3 (%2) wants to return an asset to the store and needs your approval.\\Department: %12\Asset: %4 (%5)\Reason: %6\\Please approve or reject the return on the %11 or in Business Central under Requests to Approve. Once you approve it, a store keeper will receive the item.\\Regards,\Kifiya Admin Team';
        DefRetSubmittedTxt: Label 'Dear %3,\\Your request to return %4 (%5) has been sent to the Store Manager for approval.\\Regards,\Kifiya Admin Team';
        DefRetToKeeperTxt: Label 'Dear Store Keeper,\\The Store Manager (%8) has approved the return of an asset by %3 (%2).\\Asset: %4 (%5)\Reason: %6\\When you have the item, accept it on the %11 or in Business Central under Requests to Approve (or use Return Item on Employee Items). Rejecting it leaves the item with the employee.\\Regards,\Kifiya Admin Team';
        DefRetManagerApprovedTxt: Label 'Dear %3,\\The Store Manager (%8) has approved your return of %4 (%5). Please bring it to the store. It stays assigned to you until a store keeper receives it.\\Regards,\Kifiya Admin Team';
        DefRetReceivedTxt: Label 'Dear %3,\\The store (%8) has received %4 (%5). It is no longer assigned to you.\\Regards,\Kifiya Admin Team';
        DefRetRejectedTxt: Label 'Dear %3,\\Your return of %4 (%5) was not accepted by %8, so it is still assigned to you.\\Reason for rejection: %9\\Regards,\Kifiya Admin Team';
}
