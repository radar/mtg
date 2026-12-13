# frozen_string_literal: true

require "spec_helper"

# Every cost answers `Costs::Protocol` (`can_pay?(player)`, `question(player, id:)`, `pay_answer(player, answer)`), so
# an action can pay any cost without knowing its class. A new cost class fails here until it does too.
RSpec.describe Magic::Costs::Protocol do
  not_costs = %w[parser protocol invalid_payment]

  cost_classes = Dir[File.expand_path("../../lib/magic/costs/*.rb", __dir__)].sort.filter_map do |path|
    name = File.basename(path, ".rb")
    next if not_costs.include?(name)

    Magic::Costs.const_get(name.split("_").map(&:capitalize).join)
  end

  it "finds the cost classes" do
    expect(cost_classes.size).to be > 40
  end

  cost_classes.each do |cost_class|
    describe cost_class do
      it "answers can_pay?(player) with exactly one argument" do
        expect(cost_class.method_defined?(:can_pay?)).to be(true)
        positional = cost_class.instance_method(:can_pay?).parameters.count { |type, _| %i[req opt].include?(type) }
        expect(positional).to eq(1)
      end

      it "answers question(player, id:)" do
        expect(cost_class.method_defined?(:question)).to be(true)
        parameters = cost_class.instance_method(:question).parameters
        expect(parameters.count { |type, _| type == :req }).to eq(1)
        expect(parameters).to include([:key, :id])
      end

      it "answers pay_answer(player, answer)" do
        expect(cost_class.method_defined?(:pay_answer)).to be(true)
        positional = cost_class.instance_method(:pay_answer).parameters.count { |type, _| %i[req opt].include?(type) }
        expect(positional).to eq(2)
      end
    end
  end
end
