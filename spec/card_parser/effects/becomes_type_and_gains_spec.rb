# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Kellan's levels: \"If ~ is a <Type>, it becomes a [P/T] <Types> and gains ...\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Planar Trailblazer {R}\nLegendary Creature — Human Faerie Scout\n" \
      "{1}{R}: If Parsed Planar Trailblazer is a Scout, it becomes a Human Faerie Detective and gains \"Whenever Parsed Planar Trailblazer deals combat damage to a player, exile the top card of your library. You may play that card this turn.\"\n" \
      "{2}{R}: If Parsed Planar Trailblazer is a Detective, it becomes a 3/2 Human Faerie Rogue and gains double strike.\n2/1\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedPlanarTrailblazer)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:kellan) { ResolvePermanent("Parsed Planar Trailblazer", owner: p1) }

  def level(index, mana)
    p1.add_mana(red: mana)
    p1.activate_ability(ability: kellan.activated_abilities[index]) do
      mana == 2 ? _1.pay_mana(generic: { red: 1 }, red: 1) : _1.pay_mana(generic: { red: 2 }, red: 1)
    end
    game.stack.resolve!
  end

  def type?(name) = kellan.types.include?(Magic::Types::Creatures[name])

  # Returns the library's top card as combat began (the draw step has happened by then).
  def attack
    skip_to_combat!
    top = p1.library.cards.first
    current_turn.declare_attackers!
    current_turn.declare_attacker(kellan, target: p2)
    go_to_combat_damage!
    game.settle!
    top
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  describe "\"{1}{R}: If ~ is a Scout, it becomes a Human Faerie Detective and gains \"Whenever ~ deals combat damage to a player, exile the top card of your library. You may play that card this turn.\"\"" do
    it "becomes a Detective, for good" do
      level(0, 2)
      current_turn.end!
      current_turn.cleanup!

      expect(type?("Detective")).to eq(true)
      expect(type?("Scout")).to eq(false)
      expect([kellan.power, kellan.toughness]).to eq([2, 1])
    end

    it "exiles the top card on combat damage to a player, playable this turn" do
      level(0, 2)
      top = attack

      expect(p2.life).to eq(18)
      expect(game.exile.cards).to include(top)
      expect(game.play_permissions.permits?(top, p1)).to eq(true)
    end

    it "has no combat damage trigger before levelling up" do
      attack

      expect(game.exile.cards).to be_empty
    end

    it "does nothing when it isn't a Scout" do
      level(0, 2)
      level(1, 3)
      level(0, 2)

      expect(type?("Rogue")).to eq(true)
      expect(type?("Detective")).to eq(false)
    end
  end

  describe "\"{2}{R}: If ~ is a Detective, it becomes a 3/2 Human Faerie Rogue and gains double strike.\"" do
    it "does nothing while it is a Scout" do
      level(1, 3)

      expect(type?("Rogue")).to eq(false)
      expect([kellan.power, kellan.toughness]).to eq([2, 1])
      expect(kellan).not_to have_keyword(Magic::Cards::Keywords::DOUBLE_STRIKE)
    end

    it "becomes a 3/2 Rogue with double strike for good, keeping the Detective's trigger" do
      level(0, 2)
      level(1, 3)
      current_turn.end!
      current_turn.cleanup!
      game.next_turn
      game.next_turn

      expect(type?("Rogue")).to eq(true)
      expect(type?("Detective")).to eq(false)
      expect([kellan.power, kellan.toughness]).to eq([3, 2])
      expect(kellan).to have_keyword(Magic::Cards::Keywords::DOUBLE_STRIKE)

      top = attack
      expect(game.exile.cards).to include(top)
      expect(game.exile.cards.size).to eq(2) # double strike: combat damage twice
      expect(p2.life).to eq(14)
    end
  end
end
