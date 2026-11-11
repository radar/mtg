# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "\"{T}: Add one mana of the chosen color.\" (Heraldic Banner)" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Chosen Banner {3}\nArtifact\nAs ~ enters, choose a color.\n{T}: Add one mana of the chosen color.\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  it "adds one mana of the color chosen as it entered" do
    banner = ResolvePermanent("Parsed Chosen Banner", owner: p1)
    game.resolve_choice!(color: :blue)
    p1.activate_ability(ability: banner.activated_abilities.first)

    expect(p1.mana_pool[:blue]).to eq(1)
    expect(p1.mana_pool[:green]).to eq(0)
  end

  it "adds a different color when another was chosen" do
    banner = ResolvePermanent("Parsed Chosen Banner", owner: p1)
    game.resolve_choice!(color: :red)
    p1.activate_ability(ability: banner.activated_abilities.first)

    expect(p1.mana_pool[:red]).to eq(1)
    expect(p1.mana_pool[:blue]).to eq(0)
  end
end
