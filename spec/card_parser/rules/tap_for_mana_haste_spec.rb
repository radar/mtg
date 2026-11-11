# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"{T}: Add {R}. If that mana is spent on a Dragon creature spell, it gains haste until end of turn.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Dragon Orb {2}\nArtifact\n{T}: Add {R}. If that mana is spent on a Dragon creature spell, it gains haste until end of turn.\n"
  end
  let(:dragon_text) { "Parsed Hatchling Dragon {1}{G}\nCreature — Dragon\n2/2\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedDragonOrb)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    unless Magic::Cards.const_defined?(:ParsedHatchlingDragon)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(dragon_text)))
    end
    go_to_main_phase!
  end

  let!(:orb) { ResolvePermanent("Parsed Dragon Orb", owner: p1) }

  def cast_with_orb_mana(name)
    p1.activate_ability(ability: orb.activated_abilities.first)
    p1.add_mana(green: 1)
    card = Card(name, owner: p1)
    p1.hand.add(card)
    p1.cast(card:) { _1.pay_mana(generic: { red: 1 }, green: 1) }
    game.stack.resolve!
    game.tick!
    p1.creatures.find { _1.name == card.name }
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "taps for {R}" do
    p1.activate_ability(ability: orb.activated_abilities.first)

    expect(orb).to be_tapped
    expect(p1.restricted_mana.map(&:color)).to eq([:red])
  end

  it "gives a Dragon creature spell cast with that mana haste" do
    expect(cast_with_orb_mana("Parsed Hatchling Dragon")).not_to be_summoning_sick
  end

  it "gives no haste to a non-Dragon creature spell" do
    expect(cast_with_orb_mana("Grizzly Bears")).to be_summoning_sick
  end
end
