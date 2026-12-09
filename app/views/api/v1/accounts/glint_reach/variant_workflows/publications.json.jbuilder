json.payload @publications do |publication|
  json.partial! 'api/v1/models/glint_reach/publication', formats: [:json], publication: publication
end
