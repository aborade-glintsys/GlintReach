json.payload @tracking_links do |tracking_link|
  json.partial! 'api/v1/models/glint_reach/tracking_link', formats: [:json], tracking_link: tracking_link
end
