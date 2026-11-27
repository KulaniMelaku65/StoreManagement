codeunit 60186 "Store ESS Upgrade"
{
    // Same as Store ESS Install, for an upgrade of an app that is already
    // installed (a new version number). Only adds missing templates.
    Subtype = Upgrade;

    trigger OnUpgradePerCompany()
    var
        StoreESSNotificationMgt: Codeunit "Store ESS Notification Mgt.";
    begin
        StoreESSNotificationMgt.InitTemplates();
    end;
}
