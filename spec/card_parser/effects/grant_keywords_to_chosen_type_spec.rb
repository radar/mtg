# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "When ~ enters, choose a creature type. Other permanents you control of that type gain hexproof and indestructible until end of turn." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Elven Guardian {1}{G}
      Creature — Elf Warrior
      When ~ enters, choose a creature type. Other permanents you control of that type gain hexproof and indestructible until end of turn.
      2/2
    TEXT
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  it "grants the keywords to the other permanents of the chosen type until end of turn" do
    elf = ResolvePermanent("Llanowar Elves", owner: p1)
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    opponent_elf = ResolvePermanent("Llanowar Elves", owner: p2)
    guardian = ResolvePermanent("Parsed Elven Guardian", owner: p1)
    game.settle!
    game.resolve_choice!(creature_type: "Elf")

    expect(elf).to have_keyword(:hexproof)
    expect(elf).to have_keyword(:indestructible)
    expect(guardian).not_to have_keyword(:hexproof)
    expect(bears).not_to have_keyword(:hexproof)
    expect(opponent_elf).not_to have_keyword(:hexproof)

    current_turn.end!
    current_turn.cleanup!
    expect(elf).not_to have_keyword(:hexproof)
  end
end
