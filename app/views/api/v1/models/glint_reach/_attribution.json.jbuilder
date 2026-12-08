json.id attribution.id
json.campaign_id attribution.campaign_id
json.content_variant_id attribution.content_variant_id
json.publication_id attribution.publication_id
json.tracking_link_id attribution.tracking_link_id
json.conversation_id attribution.conversation_id
json.touch_model attribution.touch_model
json.source attribution.source
json.confidence attribution.confidence
json.evidence attribution.evidence
json.campaign do
  json.id attribution.campaign.id
  json.name attribution.campaign.name
  json.objective attribution.campaign.objective
  json.status attribution.campaign.status
end
if attribution.content_variant
  json.platform attribution.content_variant.platform
else
  json.platform attribution.evidence['utm_source']
end
json.created_at attribution.created_at.to_i
