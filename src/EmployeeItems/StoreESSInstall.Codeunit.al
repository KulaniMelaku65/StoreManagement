codeunit 60185 "Store ESS Install"
{
    // Puts the default wording of the asset request/return emails on the
    // Notification Setup FIN page, in every company, when the app is installed.
    // Templates that already exist are not touched.
    Subtype = Install;

    trigger OnInstallAppPerCompany()
    var
        StoreESSNotificationMgt: Codeunit "Store ESS Notification Mgt.";
    begin
        StoreESSNotificationMgt.InitTemplates();
    end;
}
