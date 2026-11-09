# frozen_string_literal: true

require "spec_helper"

RSpec.describe "spell // land double-faced cards" do
  let(:text) do
    <<~TEXT
      Test Ambush {1}{W}
      Instant
      Test Ambush deals 3 damage to target attacking or blocking creature.
      ----
      Test Field
      Land
      As this land enters, you may pay 3 life. If you don't, it enters tapped.
      {T}: Add {W}.
    TEXT
  end
  let(:source) { Magic::CardGenerator.generate(Magic::CardParser.parse(text)) }

  it "writes a land back face with shock life, then the front face naming it" do
    expect(source).to include('TestField = Card("Test Field")', "def shock_life = 3", "back_face TestField")
  end

  it "builds the Oracle plain text with two faces" do
    card = { "name" => "A // B", "card_faces" => [{ "name" => "A", "mana_cost" => "{W}", "type_line" => "Instant", "oracle_text" => "Draw a card." },
                                                  { "name" => "B", "mana_cost" => "", "type_line" => "Land", "oracle_text" => "{T}: Add {W}." }] }
    expect(Magic::DynamicCard.plain_text(card)).to eq("A {W}\nInstant\nDraw a card.\n----\nB\nLand\n{T}: Add {W}.\n")
  end
end
