json.id outcome.id
json.campaign_id outcome.campaign_id
json.conversation_id outcome.conversation_id
json.conversation_display_id outcome.conversation&.display_id
json.attribution_id outcome.attribution_id
json.kind outcome.kind
json.notes outcome.notes
json.occurred_at outcome.occurred_at.to_i
json.recorded_by do
  json.id outcome.recorded_by_id
  json.name outcome.recorded_by&.name
end
json.created_at outcome.created_at.to_i
