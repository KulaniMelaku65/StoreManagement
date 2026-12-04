enum 60190 "Store Dash. Activity"
{
    // What a row of the monthly activity endpoint counts.
    Extensible = true;

    value(0; PurchaseOrder)
    {
        Caption = 'Purchase Order';
    }
    value(1; Purchased)
    {
        Caption = 'Purchased';
    }
    value(2; Issued)
    {
        Caption = 'Issued';
    }
    value(3; Returned)
    {
        Caption = 'Returned';
    }
}
