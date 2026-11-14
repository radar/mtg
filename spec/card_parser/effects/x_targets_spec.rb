# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

# "{X}, {T}: Untap X target lands." (Candelabra of Tawnos): exactly X different targets, chosen on activation.
RSpec.describe Magic::CardParser::Effects::XTargets do
  include CardParserHelpers
  include_context "two player game"

  let!(:forest) { ResolvePermanent("Forest", owner: p1) }
  let!(:island) { ResolvePermanent("Island", owner: p1) }
  let!(:mountain) { ResolvePermanent("Mountain", owner: p2) }

  def activate(permanent, x, *targets)
    p1.add_mana(colorless: x)
    p1.activate_ability(ability: permanent.activated_abilities.first, value_for_x: x) do |a|
      a.targeting(*targets)
      a.pay_mana(x: { colorless: x }) if x.positive?
    end
    game.stack.resolve!
    game.settle!
  end

  context "Candelabra of Tawnos" do
    let(:text) { "Parsed Tawnos Candelabra {1}\nArtifact\n{X}, {T}: Untap X target lands.\n" }
    let(:candelabra) { ResolvePermanent("Parsed Tawnos Candelabra", owner: p1) }

    before { load_card(text) }

    it "is supported" do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
    end

    it "untaps X target lands" do
      [forest, island, mountain].each(&:tap!)
      activate(candelabra, 2, forest, mountain)

      expect(forest).to be_untapped
      expect(mountain).to be_untapped
      expect(island).to be_tapped
    end

    it "takes exactly X different targets" do
      action = p1.prepare_activate_ability(ability: candelabra.activated_abilities.first, value_for_x: 2)

      expect(action.valid_targets?(forest)).to eq(false)
      expect(action.valid_targets?(forest, forest)).to eq(false)
      expect(action.valid_targets?(forest, island, mountain)).to eq(false)
      expect(action.valid_targets?(forest, island)).to eq(true)
    end
  end

  it "taps X target lands for {X}{X}{1} (Floodwater Dam)" do
    load_card("Parsed Flood Dam {3}\nArtifact\n{X}{X}{1}, {T}: Tap X target lands.\n")
    dam = ResolvePermanent("Parsed Flood Dam", owner: p1)
    p1.add_mana(colorless: 3)
    p1.activate_ability(ability: dam.activated_abilities.first, value_for_x: 1) do |a|
      a.targeting(mountain)
      a.pay_mana(generic: { colorless: 1 }, x: { colorless: 2 })
    end
    game.stack.resolve!

    expect(mountain).to be_tapped
    expect(p1.mana_pool.values.sum).to eq(0)
  end

  it "destroys X target lands (Orcish Settlers)" do
    load_card("Parsed Orc Settlers {1}{R}\nCreature — Orc\n{X}{X}{R}, {T}, Sacrifice ~: Destroy X target lands.\n1/1\n")
    settlers = ResolvePermanent("Parsed Orc Settlers", owner: p1)
    p1.add_mana(red: 3)
    p1.activate_ability(ability: settlers.activated_abilities.first, value_for_x: 1) do |a|
      a.targeting(mountain)
      a.pay_mana(red: 1, x: { red: 2 })
    end
    game.stack.resolve!
    game.settle!

    expect(p2.graveyard.cards.map(&:name)).to include("Mountain")
    expect(p1.graveyard.cards.map(&:name)).to include("Parsed Orc Settlers")
  end

  it "only reads an activated ability's X" do
    expect(described_class.parse("Tap X target lands.")).to be_nil
  end
end
