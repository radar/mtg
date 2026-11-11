# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Whenever ~ attacks, you may tap another untapped Merfolk you control. When you do, return target creature card with mana value 3 or less from your graveyard to the battlefield." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Merfolk Guide {2}{U}
      Creature — Merfolk Scout
      Whenever ~ attacks, you may tap another untapped Merfolk you control. When you do, return target creature card with mana value 3 or less from your graveyard to the battlefield.
      3/2
    TEXT
  end
  let!(:guide_class) do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
  end
  let!(:guide) { ResolvePermanent("Parsed Merfolk Guide", owner: p1) }
  let(:bears) { Card("Grizzly Bears", owner: p1) }

  before { p1.graveyard.add(bears) }

  def attack_with_guide
    skip_to_combat!
    yield if block_given?
    current_turn.declare_attackers!
    p1.declare_attacker(attacker: guide, target: p2)
    current_turn.attackers_declared!
    game.settle!
  end

  it "taps another Merfolk, then returns the card" do
    shorethief = ResolvePermanent("Triton Shorethief", owner: p1)
    attack_with_guide
    game.resolve_choice!(tap: shorethief)
    game.settle!

    expect(shorethief).to be_tapped
    expect(bears.zone).to be_battlefield
  end

  it "doesn't offer a non-Merfolk creature" do
    ResolvePermanent("Llanowar Elves", owner: p1)
    attack_with_guide

    expect(game.choices).to be_empty
  end
end
