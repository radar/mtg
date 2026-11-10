# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::LandfallPayCopyAttachedOrInsect do
  include_context "two player game"

  let(:text) do
    "Parsed Hedge Monk {1}{G}\nEnchantment Creature — Insect Monk\nBestow {1}{G}\n" \
      "Enchanted creature gets +1/+1.\n" \
      "Whenever a land you control enters, you may pay {1}{G} if ~ is attached to a creature you control. " \
      "If you do, create a token that's a copy of that creature. " \
      "If you didn't create a token this way, create a 1/1 green Insect creature token.\n1/1\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedHedgeMonk)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  def insects = p1.creatures.select { _1.name == "Insect" }

  def bestow_on(target)
    p1.add_mana(green: 2)
    p1.cast_as(:bestowed, card: Card("Parsed Hedge Monk", owner: p1)) do |a|
      a.pay_mana(generic: { green: 1 }, green: 1).targeting(target)
    end
    game.stack.resolve!
    game.settle!
    game.tick!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "creates a 1/1 Insect when a land enters and it is not attached" do
    ResolvePermanent("Parsed Hedge Monk", owner: p1)
    ResolvePermanent("Forest", owner: p1)
    game.settle!

    expect(insects.size).to eq(1)
  end

  context "bestowed on a creature you control" do
    let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }

    before { bestow_on(bears) }

    it "creates a token copy of the creature when you pay {1}{G}" do
      p1.add_mana(green: 2)
      ResolvePermanent("Forest", owner: p1)
      game.settle!
      game.resolve_choice!(payment: { generic: { green: 1 }, green: 1 })
      game.settle!

      expect(p1.creatures.count { _1.name == "Grizzly Bears" }).to eq(2)
      expect(insects).to be_empty
    end

    it "creates an Insect instead when you decline to pay" do
      p1.add_mana(green: 2)
      ResolvePermanent("Forest", owner: p1)
      game.settle!
      game.skip_choice!
      game.settle!

      expect(p1.creatures.count { _1.name == "Grizzly Bears" }).to eq(1)
      expect(insects.size).to eq(1)
    end

    it "creates an Insect when you cannot pay" do
      ResolvePermanent("Forest", owner: p1)
      game.settle!

      expect(insects.size).to eq(1)
    end
  end

  context "bestowed on a creature an opponent controls" do
    let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }

    before { bestow_on(bears) }

    it "only creates an Insect, with no choice to copy the creature" do
      p1.add_mana(green: 2)
      ResolvePermanent("Forest", owner: p1)
      game.settle!

      expect(game.choices).to be_empty
      expect(insects.size).to eq(1)
    end
  end
end
