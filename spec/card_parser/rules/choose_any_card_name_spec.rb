# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "\"As ~ enters, look at an opponent's hand, then choose any card name.\"" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Spyglass {2}\nArtifact\nAs ~ enters, look at an opponent's hand, then choose any card name.\n" \
      "Activated abilities of sources with the chosen name can't be activated unless they're mana abilities.\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:archive) { ResolvePermanent("Hedron Archive", owner: p1) }

  it "names a card as it enters and locks that source's non-mana abilities until it leaves" do
    spyglass = ResolvePermanent("Parsed Spyglass", owner: p2)
    game.settle!
    game.resolve_choice!(choice: "Hedron Archive")
    game.tick!

    expect(spyglass.chosen_card_name).to eq("Hedron Archive")
    p1.add_mana(red: 2)
    expect do
      p1.activate_ability(ability: archive.activated_abilities.last) { |a| a.pay_mana(generic: { red: 2 }) }
    end.to raise_error(Magic::IllegalAction, /can't be activated/)

    spyglass.destroy!
    game.settle!
    p1.add_mana(red: 2)
    p1.activate_ability(ability: archive.activated_abilities.last) { |a| a.pay_mana(generic: { red: 2 }) }
    game.stack.resolve!
    game.settle!

    expect(p1.graveyard.cards).to include(archive.card)
  end
end
