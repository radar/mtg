# frozen_string_literal: true

require "spec_helper"

RSpec.describe "parsed 'pay any amount of {E}' spells" do
  include_context "two player game"

  def build(name, text)
    return if Magic::Cards.const_defined?(name)

    TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
  end

  before { go_to_main_phase! }

  describe "damage equal to the energy paid" do
    before do
      build(:ParsedPayAnyDamage, <<~CARD)
        Parsed Pay Any Damage {R}
        Instant
        Choose target creature or planeswalker. You get {E}{E}{E}, then you may pay any amount of {E}. ~ deals that much damage to that permanent.
      CARD
    end

    let!(:bear) { ResolvePermanent("Grizzly Bears", owner: p2) }
    let!(:ox) { ResolvePermanent("Birds Of Paradise", owner: p2) }

    it "deals damage equal to the energy paid" do
      card = Card("ParsedPayAnyDamage", owner: p1)
      p1.hand.add(card)
      p1.add_mana(red: 1)
      p1.cast(card:) { |a| a.pay_mana(red: 1).targeting(bear) }
      game.stack.resolve!
      expect(p1.energy).to eq(3)
      game.resolve_choice!(amount: 2)
      game.settle!
      expect(p1.energy).to eq(1)
      expect(bear.damage).to eq(2)
    end

    it "deals no damage when declined" do
      card = Card("ParsedPayAnyDamage", owner: p1)
      p1.hand.add(card)
      p1.add_mana(red: 1)
      p1.cast(card:) { |a| a.pay_mana(red: 1).targeting(bear) }
      game.stack.resolve!
      game.skip_choice!
      game.settle!
      expect(p1.energy).to eq(3)
      expect(bear.damage).to eq(0)
    end
  end

  describe "destroy each by energy paid" do
    before do
      build(:ParsedPayAnyWrath, <<~CARD)
        Parsed Pay Any Wrath {2}{W}
        Sorcery
        You get {E}{E}{E}, then you may pay any amount of {E}. Destroy each artifact, creature, and enchantment with mana value less than or equal to the amount of {E} paid this way.
      CARD
    end

    let!(:bear) { ResolvePermanent("Grizzly Bears", owner: p2) }
    let!(:bird) { ResolvePermanent("Birds Of Paradise", owner: p2) }

    it "destroys permanents up to the energy paid" do
      card = Card("ParsedPayAnyWrath", owner: p1)
      p1.hand.add(card)
      p1.add_mana(white: 3)
      p1.cast(card:) { |a| a.pay_mana(generic: { white: 2 }, white: 1) }
      game.stack.resolve!
      game.resolve_choice!(amount: 1)
      game.settle!
      expect(p2.graveyard.cards.map(&:name)).to eq(["Birds of Paradise"])
      expect(bear.zone).to eq(game.battlefield)
    end
  end
end
