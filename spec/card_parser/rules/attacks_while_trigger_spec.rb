# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Whenever ~ attacks while you control a creature with power 4 or greater, ..." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Courageous Goblin {1}{R}\nCreature — Goblin\n" \
      "Whenever this creature attacks while you control a creature with power 4 or greater, " \
      "this creature gets +1/+0 and gains menace until end of turn.\n2/2\n"
  end

  before { load_card(text) }

  let!(:goblin) { ResolvePermanent("Parsed Courageous Goblin", owner: p1) }

  def attack
    go_to_main_phase!
    current_turn.beginning_of_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker: goblin, target: p2)
    current_turn.attackers_declared!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    ruby = "Parsed Ruby {R}{G}\nLegendary Creature — Human Scout\nHaste\n" \
           "Whenever Parsed Ruby attacks while you control a creature with power 4 or greater, Parsed Ruby gets +2/+2 until end of turn.\n" \
           "{T}: Add {R} or {G}.\n1/2\n"
    expect(Magic::CardParser::Coverage.check(ruby)).to be_supported
  end

  it "gets +1/+0 and menace with a 4-power creature" do
    ResolvePermanent("Onakke Ogre", owner: p1)
    attack
    expect(goblin.power).to eq(3)
    expect(goblin.has_keyword?(Magic::Cards::Keywords::MENACE)).to be(true)
  end

  it "gets nothing without one" do
    ResolvePermanent("Grizzly Bears", owner: p1)
    attack
    expect(goblin.power).to eq(2)
    expect(goblin.has_keyword?(Magic::Cards::Keywords::MENACE)).to be(false)
  end
end
