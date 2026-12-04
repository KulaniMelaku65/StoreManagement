tableextension 60187 "Store Dash. Location Ext" extends Location
{
    fields
    {
        field(60100; "Store Dashboard Group"; Enum "Store Dash. Location Group")
        {
            Caption = 'Dashboard Group';
            DataClassification = CustomerContent;
            // Which custody bucket of the admin dashboard this location belongs
            // to: Fortune Warehouse, Beherawi Store, HQ, Region, Franchise Shop
            // or Terminal. Returned as locationGroup by the dashboard endpoints.
        }
    }
}
