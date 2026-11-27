codeunit 60184 "Store ESS Approval Context"
{
    // Remembers, for the length of one ESS approve/reject call, that the
    // middleware is acting for a named employee on one approval entry.
    //  - Lets that entry be approved/rejected without the service user being
    //    an Approval Administrator (BC's check for acting on someone else's
    //    entry), and only that entry.
    //  - Carries the full rejection reason (BC's comment lines hold 80 chars).
    SingleInstance = true;

    var
        ActiveEntryNo: Integer;
        ActingEmployeeNo: Code[20];
        Reason: Text;

    procedure Start(EntryNo: Integer; EmployeeNo: Code[20]; RejectionReason: Text)
    begin
        ActiveEntryNo := EntryNo;
        ActingEmployeeNo := EmployeeNo;
        Reason := RejectionReason;
    end;

    procedure Stop()
    begin
        ActiveEntryNo := 0;
        ActingEmployeeNo := '';
        Reason := '';
    end;

    procedure IsActiveFor(EntryNo: Integer): Boolean
    begin
        exit((ActiveEntryNo <> 0) and (ActiveEntryNo = EntryNo));
    end;

    procedure GetActingEmployeeNo(): Code[20]
    begin
        exit(ActingEmployeeNo);
    end;

    procedure GetReason(): Text
    begin
        exit(Reason);
    end;
}
