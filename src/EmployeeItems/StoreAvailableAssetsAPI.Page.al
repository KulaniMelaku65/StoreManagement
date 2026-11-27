page 60185 "Store Available Assets API"
{
    // The catalogue the ESS portal shows when an employee requests an asset:
    // every tagged unit on the Asset Register that is in the store (Available)
    // and that nobody has an open request for yet. The employee picks one and
    // sends its tagNo to assetRequests.
    //
    //   api/Kifiya/KifiyaGroup/v1.0/companies(<id>)/availableAssets?$top=50&$count=true
    //   By class:       ...$filter=assetClass eq 'IT'
    //   By type:        ...$filter=assetType eq 'LAP'
    //   Free text:      ...$filter=contains(description,'lap') or contains(model,'lap')
    //   At a location:  ...$filter=location eq 'HQ'
    PageType = API;
    Caption = 'Available Assets';
    APIPublisher = 'Kifiya';
    APIGroup = 'KifiyaGroup';
    APIVersion = 'v1.0';
    EntityName = 'availableAsset';
    EntitySetName = 'availableAssets';
    SourceTable = "Store Asset Register";
    SourceTableView = where("Availability Status" = const(Available), "Open Request Exists" = const(false));
    ODataKeyFields = SystemId;
    DelayedInsert = true;
    Editable = false;
    InsertAllowed = false;
    ModifyAllowed = false;
    DeleteAllowed = false;
    DataAccessIntent = ReadOnly;

    layout
    {
        area(content)
        {
            repeater(Assets)
            {
                field(systemId; Rec.SystemId)
                {
                    Caption = 'System Id';
                }
                field(tagNo; Rec."Tag No.")
                {
                    Caption = 'Tag No.';
                }
                field(description; Rec.Description)
                {
                    Caption = 'Description';
                }
                field(assetClass; Rec.Category)
                {
                    Caption = 'Asset Class';
                }
                field(assetType; Rec."Type")
                {
                    Caption = 'Asset Type';
                }
                field(model; Rec.Model)
                {
                    Caption = 'Model';
                }
                field(serialNo; Rec."Serial No.")
                {
                    Caption = 'Serial No.';
                }
                field(condition; Rec.Status)
                {
                    Caption = 'Condition';
                }
                field(location; Rec."Location Code")
                {
                    Caption = 'Location';
                }
                field(systemModifiedAt; Rec.SystemModifiedAt)
                {
                    Caption = 'Modified At';
                }
            }
        }
    }
}
