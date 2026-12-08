json.meta do
  json.count @count
  json.current_page @current_page
end
json.payload @attributions do |attribution|
  json.partial! 'api/v1/models/glint_reach/attribution', formats: [:json], attribution: attribution
  json.conversation do
    json.id attribution.conversation.id
    json.display_id attribution.conversation.display_id
    json.status attribution.conversation.status
    json.contact_name attribution.conversation.contact&.name
  end
end
