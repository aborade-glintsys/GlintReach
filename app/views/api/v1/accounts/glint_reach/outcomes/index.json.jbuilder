json.payload @outcomes do |outcome|
  json.partial! 'api/v1/models/glint_reach/outcome', formats: [:json], outcome: outcome
end
