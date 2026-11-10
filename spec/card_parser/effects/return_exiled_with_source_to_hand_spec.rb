# frozen_string_literal: true

require "spec_helper"

RSpec.describe "{T}: Return the exiled card to its owner's hand." do
  include_context "two player game"

  let(:text) { "Parsed Vault\nLand\n{T}: Return the exiled card to its owner's hand.\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedVault)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:vault) { ResolvePermanent("Parsed Vault", owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "returns the card exiled with the source to its owner's hand" do
    card = Card("Colossal Dreadmaw", owner: p1)
    p1.hand.add(card)
    vault.exile_with_this!(card)
    game.settle!
    expect(p1.hand.cards).not_to include(card)

    p1.activate_ability(ability: vault.activated_abilities.first)
    game.stack.resolve!

    expect(p1.hand.cards).to include(card)
    expect(vault.exiled_cards.to_a).to be_empty
  end
end
