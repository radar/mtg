# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Effects::ReturnFromGraveyard do
  it "accepts 'instant or sorcery card'" do
    text = "Test Thing {1}{W}\nCreature — Monk\nWhen ~ enters, return target instant or sorcery card from your graveyard to your hand.\n1/1\n"
    source = Magic::CardGenerator.generate(Magic::CardParser.parse(text))
    expect(source).to include('_1.type?("Instant") || _1.type?("Sorcery")')
  end
end
