enum 60189 "Store Dash. Location Group"
{
    // How the admin dashboard groups locations for the custody views
    // (Fortune Warehouse, Beherawi Store, HQ, regions, franchise shops,
    // terminals). Set per location on the Location Card, field Dashboard Group.
    // The API returns the value name, so the names carry no spaces.
    Extensible = true;

    value(0; Unassigned)
    {
        Caption = 'Unassigned';
    }
    value(1; FortuneWarehouse)
    {
        Caption = 'Fortune Warehouse';
    }
    value(2; BeherawiStore)
    {
        Caption = 'Beherawi Store';
    }
    value(3; HQ)
    {
        Caption = 'HQ';
    }
    value(4; Region)
    {
        Caption = 'Region';
    }
    value(5; FranchiseShop)
    {
        Caption = 'Franchise Shop';
    }
    value(6; Terminal)
    {
        Caption = 'Terminal';
    }
    value(7; Other)
    {
        Caption = 'Other';
    }
}
