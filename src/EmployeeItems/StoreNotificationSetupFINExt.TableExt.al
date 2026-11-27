tableextension 60186 "Store Notification Setup FIN" extends "Notification Setup FIN"
{
    fields
    {
        // Fanisi fills the Tooltip box (the placeholder guide on the card) for
        // its own types; this does the same for the asset request/return emails.
        modify("Notification Type")
        {
            trigger OnAfterValidate()
            var
                StoreESSNotificationMgt: Codeunit "Store ESS Notification Mgt.";
            begin
                if StoreESSNotificationMgt.IsAssetType("Notification Type") then
                    Tooltip := StoreESSNotificationMgt.PlaceholderGuide("Notification Type");
            end;
        }
    }
}
