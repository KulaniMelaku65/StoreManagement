permissionset 60161 "STOREESSAPPROVE"
{
    Assignable = true;
    Caption = 'Store ESS Approvals';

    // For everyone who takes part in ESS asset requests and returns:
    //   - supervisors (approve their team's asset requests),
    //   - Store Managers and store keepers (second approval, accepting returns),
    //   - the ESS middleware's service user (raises the requests).
    // Lowercase = only through this app's code (indirect), so it does not let
    // anyone edit requisitions or custody rows directly. Queuing the emails
    // needs nothing extra: every user already has it (System App - Basic).
    Permissions =
        tabledata "Approval Entry" = RIM,
        tabledata "Approval Comment Line" = RI,
        tabledata "PROC-Store Requistion Header" = Rimd,
        tabledata "PROC-Store Requistion Lines" = Rimd,
        tabledata "Employee Items" = Rm,
        tabledata "Store Asset Register" = Rm,
        tabledata Employee = R,
        tabledata "User Setup" = R,
        // Email wording (Notification Setup FIN); missing templates are created on first use.
        tabledata "Notification Setup FIN" = Rim,
        tabledata "Access Control" = R,
        tabledata "Purchases & Payables Setup" = R,
        tabledata "No. Series" = R,
        tabledata "No. Series Line" = rm,
        codeunit "Store ESS Approval Mgt." = X,
        codeunit "Store ESS Approval Context" = X,
        codeunit "Store ESS Notification Mgt." = X,
        codeunit "Store ESS Asset Mgt." = X,
        codeunit "Store Asset Return Mgt." = X,
        page "Requests to Approve" = X,
        page "PROC-Store Req. Header (B)" = X,
        page "Employee Items" = X;
}
