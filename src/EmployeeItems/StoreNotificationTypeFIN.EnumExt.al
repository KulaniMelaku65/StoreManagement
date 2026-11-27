enumextension 60101 "Store Notification Type FIN" extends "Notification Type FIN"
{
    // The ESS asset request / return emails. Their wording is kept on the
    // Notification Setup FIN page like Fanisi's own notifications
    // (Notification Notes), and each can be switched off with Send Notification.
    value(60100; "Asset Request - To Supervisor") { Caption = 'Asset Request - To Supervisor'; }
    value(60101; "Asset Request - Submitted") { Caption = 'Asset Request - Submitted (to employee)'; }
    value(60102; "Asset Request - To Store Manager") { Caption = 'Asset Request - To Store Manager'; }
    value(60103; "Asset Request - Supervisor Approved") { Caption = 'Asset Request - Supervisor Approved (to employee)'; }
    value(60104; "Asset Request - Approved") { Caption = 'Asset Request - Approved (to employee)'; }
    value(60105; "Asset Request - Ready to Issue") { Caption = 'Asset Request - Ready to Issue (to store keepers)'; }
    value(60106; "Asset Request - Rejected") { Caption = 'Asset Request - Rejected (to employee)'; }
    value(60107; "Asset Request - Issued") { Caption = 'Asset Request - Issued (to employee)'; }
    value(60110; "Asset Return - To Store Manager") { Caption = 'Asset Return - To Store Manager'; }
    value(60111; "Asset Return - Submitted") { Caption = 'Asset Return - Submitted (to employee)'; }
    value(60112; "Asset Return - To Store Keeper") { Caption = 'Asset Return - To Store Keeper'; }
    value(60113; "Asset Return - Manager Approved") { Caption = 'Asset Return - Manager Approved (to employee)'; }
    value(60114; "Asset Return - Received") { Caption = 'Asset Return - Received (to employee)'; }
    value(60115; "Asset Return - Rejected") { Caption = 'Asset Return - Rejected (to employee)'; }
}
