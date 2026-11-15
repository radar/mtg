# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

# Hexproof, menace, haste and double strike counters are `Counters::KeywordCounter`s: they grant the
# keyword. Before they existed, "a menace counter" parsed as a named counter that did nothing.
RSpec.describe "Keyword counters" do
  include CardParserHelpers
  include_context "two player game"

  it "grant their keyword: hexproof, menace, haste and double strike" do
    bear = ResolvePermanent("Grizzly Bears", owner: p1)
    { "hexproof" => :hexproof?, "menace" => :menace?, "haste" => :haste?, "double strike" => :double_strike? }.each do |kind, query|
      expect(bear.public_send(query)).to be(false)
      bear.add_counter(Magic::Counters[kind])
      game.tick!
      expect(bear.public_send(query)).to be(true)
    end
  end

  context "with Mai, Jaded Edge's \"{3}: Put a double strike counter on ~.\"" do
    let(:text) { "Parsed Mai {1}{R}\nLegendary Creature — Human Warrior Ally\n{3}: Put a double strike counter on ~.\n1/3\n" }

    it "gives ~ double strike" do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
      load_card(text)
      mai = ResolvePermanent("Parsed Mai", owner: p1)

      p1.add_mana(red: 3)
      p1.activate_ability(ability: mai.activated_abilities.first) { _1.pay_mana(generic: { red: 3 }) }
      game.stack.resolve!
      game.tick!

      expect(mai.counters.of_type(Magic::Counters::DoubleStrike).count).to eq(1)
      expect(mai.double_strike?).to be(true)
    end
  end

  it "lets a summoning-sick creature with a haste counter attack" do
    bear = ResolvePermanent("Grizzly Bears", owner: p1, summoning_sick: true)
    lions = ResolvePermanent("Savannah Lions", owner: p1, summoning_sick: true)
    bear.add_counter(Magic::Counters::Haste)
    game.tick!
    skip_to_combat!
    current_turn.declare_attackers!

    expect { p1.declare_attacker(attacker: bear, target: p2) }.not_to raise_error
    expect { p1.declare_attacker(attacker: lions, target: p2) }.to raise_error(Magic::IllegalAction)
  end
end
