# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::BecomeCopyOfGraveyardPermanentWithDelirium do
  include_context "two player game"

  let(:text) do
    "Parsed Shifting Grove\nLand\n{T}: Add {G}.\n" \
      "{2}{G}{G}: ~ becomes a copy of target permanent card in your graveyard until end of turn. " \
      "Activate only if there are four or more card types among cards in your graveyard.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedShiftingGrove)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:grove) { ResolvePermanent("Parsed Shifting Grove", owner: p1) }

  def copy!(target)
    p1.add_mana(green: 4)
    p1.activate_ability(ability: grove.activated_abilities.last) { |a| a.pay_mana(generic: { green: 2 }, green: 2).targeting(target) }
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "cannot be activated with fewer than four card types in the graveyard" do
    p1.graveyard.add(Card("Grizzly Bears", owner: p1))

    expect { copy!(p1.graveyard.cards.first) }.to raise_error(Magic::IllegalAction)
  end

  context "with four card types in the graveyard" do
    let(:bears) { p1.graveyard.cards.find { _1.name == "Grizzly Bears" } }

    before do
      ["Grizzly Bears", "Rakdos Signet", "Island", "Shock"].each { p1.graveyard.add(Card(_1, owner: p1)) }
    end

    it "becomes a copy of the targeted permanent card" do
      copy!(bears)
      game.stack.resolve!
      game.tick!

      expect(grove.name).to eq("Grizzly Bears")
      expect(grove).to be_creature
    end

    it "stops being a copy at end of turn" do
      copy!(bears)
      game.stack.resolve!
      current_turn.end!
      current_turn.cleanup!

      expect(grove.name).to eq("Parsed Shifting Grove")
    end

    it "cannot target an instant card" do
      shock = p1.graveyard.cards.find { _1.name == "Shock" }

      expect { copy!(shock) }.to raise_error(StandardError)
    end
  end
end
