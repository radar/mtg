# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Each creature you control gets +3/+3 until end of turn and must be blocked this turn if able." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Joraga Invocation {4}{G}{G}\nSorcery\n" \
      "Each creature you control gets +3/+3 until end of turn and must be blocked this turn if able.\n"
  end

  before do
    load_card(text) unless Magic::Cards.const_defined?(:ParsedJoragaInvocation)
    go_to_main_phase!
  end

  let!(:bear) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:theirs) { ResolvePermanent("Grizzly Bears", owner: p2) }

  def cast!
    card = Card("Parsed Joraga Invocation", owner: p1).tap { p1.hand.add(_1) }
    p1.add_mana(green: 6)
    p1.cast(card:) { _1.pay_mana(generic: { green: 4 }, green: 2) }
    game.stack.resolve!
    game.settle!
  end

  def attack!
    skip_to_combat!
    current_turn.declare_attackers!
    current_turn.declare_attacker(bear, target: p2)
    game.settle!
    current_turn.attackers_declared!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "pumps only your creatures" do
    cast!

    expect(bear.power).to eq(5)
    expect(bear.toughness).to eq(5)
    expect(theirs.power).to eq(2)
    expect(theirs.must_be_blocked?).to be(false)
  end

  it "makes your creatures have to be blocked" do
    cast!
    attack!

    expect { current_turn.combat_damage! }.to raise_error(Magic::Game::CombatPhase::IllegalBlock, /must be blocked/)
  end

  it "is fine when blocked" do
    cast!
    attack!
    current_turn.declare_blocker(theirs, attacker: bear)

    expect { current_turn.combat_damage! }.not_to raise_error
  end

  it "doesn't force blocks without the spell" do
    attack!

    expect { current_turn.combat_damage! }.not_to raise_error
  end

  it "ends with the turn" do
    cast!
    current_turn.end!
    current_turn.cleanup!
    game.tick!
    expect(bear.power).to eq(2)

    game.next_turn
    expect(bear.must_be_blocked?).to be(false)
  end
end
