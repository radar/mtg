# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::Agent do
  subject(:agent) { described_class.new }

  it "documents the contract by raising NotImplementedError for every decision" do
    expect { agent.choose_action(nil, []) }.to raise_error(NotImplementedError)
    expect { agent.choose_targets(nil, []) }.to raise_error(NotImplementedError)
    expect { agent.choose_blockers(nil, []) }.to raise_error(NotImplementedError)
    expect { agent.choose_mana_payment(nil, {}, []) }.to raise_error(NotImplementedError)
  end

  it "answers a choice one question at a time and returns resolve!'s arguments" do
    question = Magic::Questions::PickOne.new(id: :color, options: %i[red green])
    choice = double("choice")
    allow(choice).to receive(:next_question) { |answers| answers.empty? ? [:color, question] : nil }
    allow(choice).to receive(:arguments_for) { |answers| answers }
    def agent.choose_targets(_game, targets, count: 1) = targets.last(count)

    expect(agent.resolve_choice(nil, choice)).to eq(color: :green)
  end

  describe "#answer" do
    it "sends PickOne and PickMany to choose_targets" do
      targeter = Class.new(described_class) do
        def choose_targets(_game, targets, count: 1) = targets.last(count)
      end.new

      expect(targeter.answer(nil, Magic::Questions::PickOne.new(id: :t, options: %w[a b]))).to eq("b")
      expect(targeter.answer(nil, Magic::Questions::PickMany.new(id: :t, options: %w[a b c], min: 2))).to eq(%w[b c])
    end

    it "pays mana automatically" do
      expect(agent.answer(nil, Magic::Questions::ManaPayment.new(id: :mana, cost: { generic: 1 }))).to eq(:auto)
    end

    it "raises for the kinds with no older method" do
      expect { agent.answer(nil, Magic::Questions::YesNo.new(id: :kicker)) }.to raise_error(NotImplementedError)
    end
  end
end
