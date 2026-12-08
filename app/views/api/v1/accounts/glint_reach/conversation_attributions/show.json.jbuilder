json.can_open_campaign @can_open_campaign
if @attribution
  json.attribution do
    json.partial! 'api/v1/models/glint_reach/attribution', formats: [:json], attribution: @attribution
  end
else
  json.attribution nil
end
